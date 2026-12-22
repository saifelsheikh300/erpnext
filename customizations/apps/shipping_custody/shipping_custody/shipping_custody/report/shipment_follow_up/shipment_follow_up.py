"""Shipments that need a follow-up: no tracking number, or came back."""

import frappe
from frappe import _
from frappe.utils import date_diff, getdate, nowdate

from shipping_custody.utils import STATUS_RETURNED

WITHOUT_TRACKING = "بدون رقم تتبع"
RETURNED = "مرتجع"
BOTH = "الاتنين"


def execute(filters=None):
	filters = frappe._dict(filters or {})
	return get_columns(), get_data(filters)


def get_columns():
	return [
		{"fieldname": "name", "label": _("الشحنة"), "fieldtype": "Link", "options": "Shipment", "width": 130},
		{"fieldname": "posting_date", "label": _("التاريخ"), "fieldtype": "Date", "width": 100},
		{
			"fieldname": "shipping_company",
			"label": _("شركة الشحن"),
			"fieldtype": "Link",
			"options": "Shipping Company",
			"width": 140,
		},
		{"fieldname": "customer", "label": _("العميل"), "fieldtype": "Link", "options": "Customer", "width": 160},
		{"fieldname": "reference_name", "label": _("المستند"), "fieldtype": "Data", "width": 140},
		{"fieldname": "tracking_number", "label": _("رقم التتبع"), "fieldtype": "Data", "width": 140},
		{"fieldname": "status", "label": _("الحالة"), "fieldtype": "Data", "width": 110},
		{"fieldname": "age_days", "label": _("عمرها (يوم)"), "fieldtype": "Int", "width": 100},
		{"fieldname": "cost", "label": _("التكلفة"), "fieldtype": "Currency", "width": 110},
	]


def get_data(filters):
	conditions, values = ["docstatus = 1"], {}
	if filters.get("company"):
		conditions.append("company = %(company)s")
		values["company"] = filters.company
	if filters.get("from_date"):
		conditions.append("posting_date >= %(from_date)s")
		values["from_date"] = getdate(filters.from_date)
	if filters.get("to_date"):
		conditions.append("posting_date <= %(to_date)s")
		values["to_date"] = getdate(filters.to_date)

	show = filters.get("show") or BOTH
	if show == WITHOUT_TRACKING:
		conditions.append("(tracking_number is null or tracking_number = '')")
	elif show == RETURNED:
		conditions.append("status = %(returned)s")
		values["returned"] = STATUS_RETURNED
	else:
		conditions.append(
			"((tracking_number is null or tracking_number = '') or status = %(returned)s)"
		)
		values["returned"] = STATUS_RETURNED

	rows = frappe.db.sql(
		"""
		select name, posting_date, shipping_company, customer, reference_name,
			tracking_number, status, cost
		from `tabShipment`
		where {conditions}
		order by posting_date, name
		""".format(conditions=" and ".join(conditions)),
		values,
		as_dict=True,
	)
	for row in rows:
		row["age_days"] = date_diff(nowdate(), row.posting_date) if row.posting_date else 0
	return rows
