"""Per shipping company: what the period cost, what was settled, what is due."""

import frappe
from frappe import _
from frappe.utils import getdate


def execute(filters=None):
	filters = frappe._dict(filters or {})
	return get_columns(), get_data(filters)


def get_columns():
	return [
		{
			"fieldname": "shipping_company",
			"label": _("شركة الشحن"),
			"fieldtype": "Link",
			"options": "Shipping Company",
			"width": 180,
		},
		{"fieldname": "shipments", "label": _("عدد الشحنات"), "fieldtype": "Int", "width": 110},
		{"fieldname": "total", "label": _("إجمالي التكلفة"), "fieldtype": "Currency", "width": 140},
		{"fieldname": "settled", "label": _("مسوّى"), "fieldtype": "Currency", "width": 130},
		{"fieldname": "unsettled", "label": _("مستحق (مش مسوّى)"), "fieldtype": "Currency", "width": 150},
	]


def get_data(filters):
	conditions, values = ["s.docstatus = 1"], {}
	if filters.get("company"):
		conditions.append("s.company = %(company)s")
		values["company"] = filters.company
	if filters.get("shipping_company"):
		conditions.append("s.shipping_company = %(shipping_company)s")
		values["shipping_company"] = filters.shipping_company
	if filters.get("from_date"):
		conditions.append("s.posting_date >= %(from_date)s")
		values["from_date"] = getdate(filters.from_date)
	if filters.get("to_date"):
		conditions.append("s.posting_date <= %(to_date)s")
		values["to_date"] = getdate(filters.to_date)

	return frappe.db.sql(
		"""
		select
			s.shipping_company,
			count(*) as shipments,
			sum(s.cost) as total,
			sum(case when ifnull(s.settlement, '') != '' then s.cost else 0 end) as settled,
			sum(case when ifnull(s.settlement, '') = '' then s.cost else 0 end) as unsettled
		from `tabShipment` s
		where {conditions}
		group by s.shipping_company
		order by unsettled desc, s.shipping_company
		""".format(conditions=" and ".join(conditions)),
		values,
		as_dict=True,
	)
