"""One shipment: its cost, the expense it books and the invoice it may charge."""

import frappe
from frappe import _
from frappe.model.document import Document
from frappe.utils import flt, nowdate

from shipping_custody import shipping
from shipping_custody.utils import (
	COMPANY_DOCTYPE,
	METHOD_MANUAL,
	STATUSES,
	STATUS_DELIVERED,
	STATUS_RETURNED,
	get_settings,
	money,
	shipping_cost,
)


class Shipment(Document):
	def validate(self):
		self.pull_reference()
		self.set_company()
		self.set_cost()
		self.set_status_dates()

	def on_submit(self):
		entry = shipping.post_expense(self)
		if entry:
			self.db_set("journal_entry", entry)
		shipping.add_invoice_charge(self)

	def on_cancel(self):
		shipping.reverse_expense(self)
		shipping.drop_invoice_charge(self)

	def pull_reference(self):
		"""Company, customer and value come from the invoice or note it carries."""
		details = shipping.reference_details(self.reference_doctype, self.reference_name)
		if not details:
			return
		self.company = details["company"]
		self.customer = details["customer"]
		self.invoice_value = details["invoice_value"]

	def set_company(self):
		if not self.company:
			self.company = get_settings().company
		if not self.company:
			frappe.throw(_("حدد الشركة في الشحنة أو في إعدادات الشحن."))

	def set_cost(self):
		row = frappe.db.get_value(
			COMPANY_DOCTYPE,
			self.shipping_company,
			["calculation_method", "rate", "supplier", "expense_account"],
			as_dict=True,
		)
		if not row:
			frappe.throw(_("شركة الشحن {0} مش موجودة.").format(self.shipping_company))

		self.supplier = row.supplier
		if not self.expense_account:
			self.expense_account = row.expense_account or get_settings().shipping_expense_account

		if row.calculation_method == METHOD_MANUAL:
			self.cost = money(self.cost)
		else:
			self.cost = shipping_cost(
				row.calculation_method, row.rate, self.weight, self.invoice_value, self.cost
			)
		if flt(self.cost) < 0:
			frappe.throw(_("تكلفة الشحن مش ممكن تكون بالسالب."))

	def set_status_dates(self):
		if self.status not in STATUSES:
			frappe.throw(_("حالة غير معروفة: {0}").format(self.status))
		if self.status == STATUS_DELIVERED and not self.delivered_on:
			self.delivered_on = nowdate()
		if self.status == STATUS_RETURNED and not self.returned_on:
			self.returned_on = nowdate()
