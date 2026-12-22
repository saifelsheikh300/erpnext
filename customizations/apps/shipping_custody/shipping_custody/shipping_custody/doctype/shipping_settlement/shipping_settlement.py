"""A month of shipments for one shipping company, and the payment that closes it."""

import frappe
from frappe import _
from frappe.model.document import Document
from frappe.utils import flt, getdate, nowdate

from shipping_custody.utils import (
	COMPANY_DOCTYPE,
	SETTINGS_DOCTYPE,
	SHIPMENT_DOCTYPE,
	settlement_total,
)


class ShippingSettlement(Document):
	def validate(self):
		self.check_dates()
		self.pull_costs()
		self.check_lines()

	def on_submit(self):
		self.pay_company()

	def on_cancel(self):
		self.cancel_payment()

	def check_dates(self):
		if self.from_date and self.to_date and getdate(self.from_date) > getdate(self.to_date):
			frappe.throw(_("«من تاريخ» بعد «إلى تاريخ»."))

	def pull_costs(self):
		"""Cost, date and customer always come from the shipment itself."""
		for row in self.shipments:
			shipment = frappe.db.get_value(
				SHIPMENT_DOCTYPE,
				row.shipment,
				["cost", "posting_date", "customer", "tracking_number", "reference_name", "shipping_company"],
				as_dict=True,
			)
			if not shipment:
				frappe.throw(_("الشحنة {0} مش موجودة.").format(row.shipment))
			if shipment.shipping_company != self.shipping_company:
				frappe.throw(
					_("الشحنة {0} لشركة {1}، مش {2}.").format(
						row.shipment, shipment.shipping_company, self.shipping_company
					)
				)
			row.cost = shipment.cost
			row.posting_date = shipment.posting_date
			row.customer = shipment.customer
			row.tracking_number = shipment.tracking_number
			row.reference_name = shipment.reference_name
		self.total_cost = settlement_total([row.as_dict() for row in self.shipments])

	def check_lines(self):
		seen = set()
		for row in self.shipments:
			if row.shipment in seen:
				frappe.throw(_("الشحنة {0} مكررة في التسوية.").format(row.shipment))
			seen.add(row.shipment)
			settled = frappe.db.get_value(SHIPMENT_DOCTYPE, row.shipment, "settlement")
			if settled and settled != self.name:
				frappe.throw(
					_("الشحنة {0} داخلة في تسوية {1} بالفعل.").format(row.shipment, settled)
				)
		if self.docstatus == 1 and flt(self.total_cost) <= 0:
			frappe.throw(_("التسوية مفيهاش مبلغ يتدفع."))

	def pay_company(self):
		"""One Payment Entry to the shipping company's supplier. Once."""
		if self.payment_entry:
			return

		settings = frappe.get_cached_doc(SETTINGS_DOCTYPE)
		supplier = frappe.db.get_value(COMPANY_DOCTYPE, self.shipping_company, "supplier")
		if not supplier:
			frappe.throw(
				_("شركة الشحن {0} مش مربوطة بمورد، فمفيش حد يتدفع له.").format(self.shipping_company)
			)
		payment_account = self.payment_account or settings.payment_account
		if not payment_account:
			frappe.throw(_("حدد الحساب اللي بيتدفع منه في التسوية أو في إعدادات الشحن."))

		from erpnext.accounts.party import get_party_account

		payment = frappe.new_doc("Payment Entry")
		payment.payment_type = "Pay"
		payment.company = self.company
		payment.posting_date = self.posting_date or nowdate()
		payment.party_type = "Supplier"
		payment.party = supplier
		payment.paid_from = payment_account
		payment.paid_to = get_party_account("Supplier", supplier, self.company)
		payment.paid_amount = flt(self.total_cost)
		payment.received_amount = flt(self.total_cost)
		payment.reference_no = self.name
		payment.reference_date = self.posting_date or nowdate()
		payment.remarks = _("تسوية شحن {0} لشركة {1}").format(self.name, self.shipping_company)
		payment.flags.ignore_permissions = True
		payment.insert()
		payment.submit()

		self.db_set("payment_entry", payment.name)
		for row in self.shipments:
			frappe.db.set_value(SHIPMENT_DOCTYPE, row.shipment, "settlement", self.name)
		self.add_comment("Info", _("اتعمل سند دفع {0} بمبلغ {1}").format(payment.name, self.total_cost))

	def cancel_payment(self):
		if self.payment_entry:
			payment = frappe.get_doc("Payment Entry", self.payment_entry)
			if payment.docstatus == 1:
				payment.flags.ignore_permissions = True
				payment.cancel()
		for row in self.shipments:
			if frappe.db.get_value(SHIPMENT_DOCTYPE, row.shipment, "settlement") == self.name:
				frappe.db.set_value(SHIPMENT_DOCTYPE, row.shipment, "settlement", None)
