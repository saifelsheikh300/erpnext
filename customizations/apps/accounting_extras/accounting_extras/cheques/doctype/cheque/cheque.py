"""The cheque lifecycle: received -> under collection -> collected -> returned.

What this file posts, and when:

- Nothing is posted while the cheque is Received or Under Collection. Those two
  statuses are the paper trail: the cheque exists, but no money has moved.
- Collecting posts one Payment Entry. An incoming cheque is a Receive from the
  customer's receivable account into the collection bank account; an outgoing
  cheque is a Pay from the payment bank account into the supplier's payable
  account. The invoices in the references table are settled by it.
- Returning posts a reversal Journal Entry built from the Payment Entry's own
  ledger rows (no account is guessed), plus a fees Journal Entry when the bank
  charged for the bounce.
- Every step is refused when the cheque is not in a status that allows it, and a
  step repeated does not post a second time: the row is locked and the existing
  entry is returned instead.
"""

import frappe
from frappe.model.document import Document
from frappe.utils import flt, getdate, nowdate

from accounting_extras import accounts
from accounting_extras.calc import (
	STATUS_COLLECTED,
	STATUS_RECEIVED,
	STATUS_RETURNED,
	STATUS_UNDER_COLLECTION,
	CalcError,
	check_transition,
	direction_label,
	fees_rows,
	reversal_rows,
)
from accounting_extras.utils import AccountingExtrasError, get_settings, log_cheque, require_account

# Fields that must not move once the cheque is posted. The status, the dates and
# the links are written by the actions below, never by hand.
PROTECTED_AFTER_SUBMIT = (
	"direction",
	"cheque_no",
	"cheque_date",
	"due_date",
	"amount",
	"currency",
	"company",
	"party_type",
	"party",
)


class Cheque(Document):
	def validate(self):
		self.validate_basics()
		self.validate_party()
		self.validate_references()
		self.validate_duplicate()
		self.validate_locked_fields()

	def validate_basics(self):
		self.amount = flt(self.amount)
		if self.amount <= 0:
			raise AccountingExtrasError("مبلغ الشيك لازم يكون أكبر من صفر.")
		if not self.company:
			raise AccountingExtrasError("اختار الشركة.")
		if not self.currency:
			self.currency = frappe.db.get_value("Company", self.company, "default_currency")
		company_currency = frappe.db.get_value("Company", self.company, "default_currency")
		if company_currency and self.currency and self.currency != company_currency:
			raise AccountingExtrasError(
				"الشيك بعملة «{}» والشركة بعملة «{}». الشيكات بعملة غير عملة الشركة مش مدعومة لسه "
				"— محتاجة قرار من سيف (TODO في SETUP.md).".format(self.currency, company_currency)
			)
		if self.due_date and self.cheque_date and getdate(self.due_date) < getdate(self.cheque_date):
			raise AccountingExtrasError("تاريخ الاستحقاق مينفعش يكون قبل تاريخ الشيك.")

	def validate_party(self):
		expected = "Customer" if self.direction == "Incoming" else "Supplier"
		if self.party_type != expected:
			self.party_type = expected
		if not self.party:
			raise AccountingExtrasError("اختار الطرف (عميل أو مورد).")
		if not frappe.db.exists(self.party_type, self.party):
			raise AccountingExtrasError("الطرف «{}» مش موجود في {}".format(self.party, self.party_type))

	def validate_references(self):
		"""The invoices a cheque settles must be the party's own kind of document."""
		expected = "Sales Invoice" if self.direction == "Incoming" else "Purchase Invoice"
		allocated = 0
		for row in self.references:
			if row.reference_doctype != expected:
				raise AccountingExtrasError(
					"الشيك {} بيتسدد بيه {} — السطر «{}» نوعه {}.".format(
						"الوارد" if self.direction == "Incoming" else "الصادر",
						expected,
						row.reference_name,
						row.reference_doctype,
					)
				)
			allocated += flt(row.allocated_amount)
		if allocated and allocated > flt(self.amount) + 0.005:
			raise AccountingExtrasError(
				"مجموع الفواتير في الشيك ({}) أكبر من مبلغ الشيك ({}).".format(allocated, flt(self.amount))
			)

	def validate_duplicate(self):
		"""The same cheque number, same bank, same direction, twice is a mistake."""
		if not (self.cheque_no and self.company):
			return
		duplicate = frappe.db.get_value(
			"Cheque",
			{
				"cheque_no": self.cheque_no,
				"company": self.company,
				"direction": self.direction,
				"docstatus": ("<", 2),
				"name": ("!=", self.name),
			},
			"name",
		)
		if duplicate:
			raise AccountingExtrasError(
				"في شيك تاني بنفس الرقم «{}» على نفس الشركة: {}".format(self.cheque_no, duplicate)
			)

	def validate_locked_fields(self):
		"""After posting, the money fields stay where they are."""
		if self.docstatus != 1 or self.is_new():
			return
		before = self.get_doc_before_save()
		if not before:
			return
		for fieldname in PROTECTED_AFTER_SUBMIT:
			if self.get(fieldname) != before.get(fieldname):
				raise AccountingExtrasError(
					"الشيك مرحّل — «{}» مش بيتعدّل بعد الترحيل. اعمل قيد عكسي أو شيك جديد.".format(fieldname)
				)

	def on_submit(self):
		if not self.status:
			frappe.db.set_value("Cheque", self.name, "status", STATUS_RECEIVED)
			self.status = STATUS_RECEIVED
		log_cheque(
			self,
			"ترحيل",
			to_status=self.status,
			notes="الشيك اتسجل. مفيش قيد محاسبي لحد ما يتحصّل.",
		)

	def on_cancel(self):
		if self.payment_entry or self.reversal_journal_entry:
			raise AccountingExtrasError(
				"الشيك ده عليه قيود (Payment Entry أو قيد ارتجاع). مينفعش يتلغي — سجّل «مرتجع» "
				"لو رجع، أو الغي القيود الأول."
			)
		log_cheque(self, "إلغاء", from_status=self.status, to_status="Cancelled")
		frappe.db.set_value("Cheque", self.name, "status", "Cancelled")

	# ------------------------------------------------------------------ actions
	@frappe.whitelist()
	def mark_under_collection(self, collection_date=None):
		"""The cheque went to the bank. No entry yet, only the date and the status."""
		self.check_posted()
		check_transition(self.status, STATUS_UNDER_COLLECTION)
		self.lock_row()
		collection_date = getdate(collection_date or nowdate())
		self.validate_collection_date(collection_date)

		previous = self.status
		frappe.db.set_value(
			"Cheque",
			self.name,
			{"status": STATUS_UNDER_COLLECTION, "collection_date": collection_date},
		)
		log_cheque(
			self,
			"تحت التحصيل",
			from_status=previous,
			to_status=STATUS_UNDER_COLLECTION,
			notes="اتسلّم للبنك بتاريخ {}".format(collection_date),
		)
		return {"status": STATUS_UNDER_COLLECTION, "collection_date": str(collection_date)}

	@frappe.whitelist()
	def collect(self, collection_date=None):
		"""The money landed: post the Payment Entry that settles the party."""
		self.check_posted()
		check_transition(self.status, STATUS_COLLECTED)
		self.lock_row()

		if self.payment_entry:
			existing = frappe.db.get_value(
				"Payment Entry", self.payment_entry, ["name", "docstatus"], as_dict=True
			)
			if existing and existing.docstatus == 1:
				return {"payment_entry": existing.name, "already_posted": True}

		collection_date = getdate(collection_date or self.collection_date or nowdate())
		self.validate_collection_date(collection_date)
		settings = get_settings(self.company)
		entry = self.make_payment_entry(collection_date, settings)

		previous = self.status
		frappe.db.set_value(
			"Cheque",
			self.name,
			{
				"status": STATUS_COLLECTED,
				"collection_date": collection_date,
				"payment_entry": entry.name,
			},
		)
		log_cheque(
			self,
			"تحصيل",
			from_status=previous,
			to_status=STATUS_COLLECTED,
			payment_entry=entry.name,
			notes="قيد الدفع اتعمل بتاريخ {}".format(collection_date),
		)
		return {"payment_entry": entry.name, "status": STATUS_COLLECTED}

	@frappe.whitelist()
	def mark_returned(self, return_date=None, reason="", fees=0):
		"""The cheque bounced: reverse what was posted, then record the bank fees."""
		self.check_posted()
		check_transition(self.status, STATUS_RETURNED)
		self.lock_row()

		return_date = getdate(return_date or nowdate())
		fees = flt(fees)
		if fees < 0:
			raise AccountingExtrasError("رسوم الارتجاع مينفعش تكون بالسالب.")
		settings = get_settings(self.company)
		previous = self.status

		reversal = None
		if self.payment_entry and not self.reversal_journal_entry:
			reversal = self.make_reversal_entry(return_date, settings)
		elif self.reversal_journal_entry:
			reversal = frappe.get_doc("Journal Entry", self.reversal_journal_entry)

		fees_entry = None
		if fees > 0 and not self.fees_journal_entry:
			fees_entry = self.make_fees_entry(return_date, fees, settings)
		elif self.fees_journal_entry:
			fees_entry = frappe.get_doc("Journal Entry", self.fees_journal_entry)

		values = {
			"status": STATUS_RETURNED,
			"return_date": return_date,
			"return_reason": reason or "",
			"return_fees": fees,
		}
		if reversal:
			values["reversal_journal_entry"] = reversal.name
		if fees_entry:
			values["fees_journal_entry"] = fees_entry.name
		frappe.db.set_value("Cheque", self.name, values)
		log_cheque(
			self,
			"مرتجع",
			from_status=previous,
			to_status=STATUS_RETURNED,
			journal_entry=reversal.name if reversal else "",
			notes=(reason or "") + (" | رسوم: {}".format(fees) if fees else ""),
		)
		return {
			"status": STATUS_RETURNED,
			"reversal_journal_entry": reversal.name if reversal else None,
			"fees_journal_entry": fees_entry.name if fees_entry else None,
		}

	# ------------------------------------------------------------------ helpers
	def check_posted(self):
		if self.docstatus != 1:
			raise AccountingExtrasError("الشيك لازم يكون مرحّل الأول.")

	def lock_row(self):
		"""Hold the row while the entry is built, so two clicks cannot post twice."""
		frappe.db.get_value("Cheque", self.name, "status", for_update=True)
		self.reload()

	def validate_collection_date(self, collection_date):
		if collection_date < getdate(self.cheque_date):
			raise AccountingExtrasError("تاريخ التحصيل مينفعش يكون قبل تاريخ الشيك.")

	def make_payment_entry(self, posting_date, settings):
		"""One Payment Entry that moves the money and settles the invoices."""
		incoming = self.direction == "Incoming"
		entry = frappe.new_doc("Payment Entry")
		entry.payment_type = "Receive" if incoming else "Pay"
		entry.company = self.company
		entry.posting_date = posting_date
		entry.party_type = self.party_type
		entry.party = self.party
		entry.paid_amount = self.amount
		entry.received_amount = self.amount
		if incoming:
			entry.paid_from = accounts.receivable_account(settings)
			entry.paid_to = require_account(settings, "collection_bank_account", "تحصيل شيك وارد")
		else:
			entry.paid_from = require_account(settings, "payment_bank_account", "دفع شيك صادر")
			entry.paid_to = accounts.payable_account(settings)
		if settings.mode_of_payment:
			entry.mode_of_payment = settings.mode_of_payment
		entry.reference_no = self.cheque_no
		entry.reference_date = self.cheque_date
		entry.remarks = "شيك {} رقم {} — {} ({})".format(
			direction_label(self.direction), self.cheque_no, self.party, self.name
		)

		for row in self.references:
			entry.append(
				"references",
				{
					"reference_doctype": row.reference_doctype,
					"reference_name": row.reference_name,
					"allocated_amount": flt(row.allocated_amount) or flt(self.amount),
				},
			)

		entry.flags.ignore_permissions = True
		entry.insert()
		entry.submit()
		return entry

	def make_reversal_entry(self, posting_date, settings):
		"""Undo exactly what the Payment Entry posted, on the same accounts."""
		gl_rows = accounts.gl_rows_of("Payment Entry", self.payment_entry)
		if not gl_rows:
			raise AccountingExtrasError(
				"Payment Entry «{}» ملهاش سطور في دفتر الأستاذ — مفيش حاجة تتعكس.".format(self.payment_entry)
			)
		rows = reversal_rows(gl_rows)
		return accounts.post_journal_entry(
			self.company,
			posting_date,
			rows,
			"ارتجاع شيك {} رقم {} — عكس {}".format(direction_label(self.direction), self.cheque_no, self.payment_entry),
			cheque_no=self.cheque_no,
			cheque_date=self.cheque_date,
			cost_center=settings.cost_center,
		)

	def make_fees_entry(self, posting_date, fees, settings):
		"""The bank charged for the bounce: an expense out of the same bank."""
		bank_account = (
			settings.collection_bank_account if self.direction == "Incoming" else settings.payment_bank_account
		)
		try:
			rows = fees_rows(fees, settings.return_fees_account, bank_account)
		except CalcError as exc:
			raise AccountingExtrasError(str(exc)) from exc
		return accounts.post_journal_entry(
			self.company,
			posting_date,
			rows,
			"رسوم ارتجاع شيك رقم {}".format(self.cheque_no),
			cheque_no=self.cheque_no,
			cheque_date=self.cheque_date,
			cost_center=settings.cost_center,
		)
