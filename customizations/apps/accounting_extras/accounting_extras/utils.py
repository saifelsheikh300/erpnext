"""Settings, the cheque log, and the error the user reads.

One settings row per company, and nothing is posted before it exists: the
accounts a cheque or a distribution touches are configuration, never a value
this app makes up. See SETUP.md, the cheques section, for the accounts and the
questions that are still open.
"""

import frappe
from frappe.utils import now_datetime

SETTINGS_DOCTYPE = "Accounting Extras Settings"
CHEQUE_LOG_DOCTYPE = "Cheque Log"


class AccountingExtrasError(frappe.ValidationError):
	"""Something the user can fix, said in Arabic."""


def get_settings(company, required=True):
	"""The settings row of a company."""
	if not company:
		raise AccountingExtrasError("اختار الشركة الأول.")
	name = frappe.db.get_value(SETTINGS_DOCTYPE, {"company": company}, "name")
	if not name:
		if not required:
			return None
		raise AccountingExtrasError(
			"مفيش إعدادات للشركة «{}». افتح Accounting Extras Settings واعمل صف ليها وحط الحسابات "
			"قبل أي ترحيل.".format(company)
		)
	return frappe.get_cached_doc(SETTINGS_DOCTYPE, name)


def require_account(settings, fieldname, what):
	"""An account a step needs, or a message naming the field that is empty."""
	account = settings.get(fieldname)
	if not account:
		raise AccountingExtrasError(
			"حقل «{}» في Accounting Extras Settings فاضي، و«{}» محتاجه.".format(fieldname, what)
		)
	return account


def log_cheque(
	cheque,
	action,
	from_status="",
	to_status="",
	payment_entry="",
	journal_entry="",
	amount=None,
	notes="",
):
	"""Write one row of Cheque Log. Never raises: a log must not stop the work."""
	try:
		doc = frappe.new_doc(CHEQUE_LOG_DOCTYPE)
		doc.cheque = cheque.name
		doc.company = cheque.company
		doc.action = action
		doc.from_status = from_status or ""
		doc.to_status = to_status or ""
		doc.payment_entry = payment_entry or ""
		doc.journal_entry = journal_entry or ""
		doc.amount = cheque.amount if amount is None else amount
		doc.notes = notes or ""
		doc.at = now_datetime()
		doc.user = frappe.session.user
		doc.flags.ignore_permissions = True
		doc.insert()
	except Exception:
		frappe.log_error(title="Accounting Extras: could not write the cheque log")
