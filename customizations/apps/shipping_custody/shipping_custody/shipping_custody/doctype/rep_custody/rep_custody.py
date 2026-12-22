"""Stock loaded on a sales rep: the transfer out, and the settlement back."""

import frappe
from frappe import _
from frappe.model.document import Document
from frappe.utils import flt

from shipping_custody import custody
from shipping_custody.utils import CUSTODY_DOCTYPE, money


class RepCustody(Document):
	def validate(self):
		self.check_warehouses()
		self.set_totals()
		self.check_one_open()

	def on_submit(self):
		entry = custody.load_stock(self)
		if entry:
			self.db_set("load_stock_entry", entry)

	def on_cancel(self):
		custody.unload_stock(self)

	def check_warehouses(self):
		if self.source_warehouse == self.custody_warehouse:
			frappe.throw(_("مخزن العهدة لازم يختلف عن المخزن المصدر."))
		company = frappe.db.get_value("Warehouse", self.source_warehouse, "company")
		if not company:
			frappe.throw(_("المخزن المصدر {0} مش موجود.").format(self.source_warehouse))
		self.company = company
		custody_company = frappe.db.get_value("Warehouse", self.custody_warehouse, "company")
		if custody_company != company:
			frappe.throw(_("مخزن العهدة تابع لشركة تانية."))

	def set_totals(self):
		total_qty, total_value = 0.0, 0.0
		for row in self.items:
			if flt(row.qty) <= 0:
				frappe.throw(_("الكمية في {0} لازم تكون أكبر من صفر.").format(row.item_code))
			row.amount = money(flt(row.qty) * flt(row.rate))
			total_qty += flt(row.qty)
			total_value += flt(row.amount)
		self.total_qty = money(total_qty)
		self.total_value = money(total_value)

	def check_one_open(self):
		"""One open custody per rep and warehouse, so the numbers stay exact."""
		other = frappe.db.get_value(
			CUSTODY_DOCTYPE,
			{
				"sales_person": self.sales_person,
				"custody_warehouse": self.custody_warehouse,
				"docstatus": 1,
				"settled": 0,
				"name": ["!=", self.name or ""],
			},
			"name",
		)
		if other:
			frappe.throw(
				_("فيه عهدة مفتوحة للمندوب على نفس المخزن: {0}. سوّيها الأول.").format(other)
			)
