"""What each rep is holding right now, and what it is worth."""

import frappe
from frappe import _

from shipping_custody.custody import state
from shipping_custody.utils import CUSTODY_DOCTYPE


def execute(filters=None):
	filters = frappe._dict(filters or {})
	return get_columns(), get_data(filters)


def get_columns():
	return [
		{
			"fieldname": "sales_person",
			"label": _("المندوب"),
			"fieldtype": "Link",
			"options": "Sales Person",
			"width": 150,
		},
		{
			"fieldname": "custody",
			"label": _("العهدة"),
			"fieldtype": "Link",
			"options": "Rep Custody",
			"width": 140,
		},
		{
			"fieldname": "custody_warehouse",
			"label": _("مخزن العهدة"),
			"fieldtype": "Link",
			"options": "Warehouse",
			"width": 160,
		},
		{"fieldname": "item_code", "label": _("الصنف"), "fieldtype": "Link", "options": "Item", "width": 140},
		{"fieldname": "loaded", "label": _("محمّل"), "fieldtype": "Float", "width": 90},
		{"fieldname": "sold", "label": _("مباع"), "fieldtype": "Float", "width": 90},
		{"fieldname": "returned", "label": _("مرتجع"), "fieldtype": "Float", "width": 90},
		{"fieldname": "on_hand", "label": _("على الرف"), "fieldtype": "Float", "width": 90},
		{"fieldname": "rate", "label": _("السعر"), "fieldtype": "Currency", "width": 100},
		{"fieldname": "value", "label": _("القيمة"), "fieldtype": "Currency", "width": 120},
	]


def get_data(filters):
	conditions = {"docstatus": 1}
	if not filters.get("include_settled"):
		conditions["settled"] = 0
	if filters.get("sales_person"):
		conditions["sales_person"] = filters.sales_person
	if filters.get("custody_warehouse"):
		conditions["custody_warehouse"] = filters.custody_warehouse

	custodies = frappe.get_all(
		CUSTODY_DOCTYPE,
		filters=conditions,
		fields=["name", "sales_person", "custody_warehouse"],
		order_by="sales_person, name",
	)

	rows = []
	for row in custodies:
		doc = frappe.get_doc(CUSTODY_DOCTYPE, row.name)
		for item in state(doc):
			rows.append(
				{
					"sales_person": row.sales_person,
					"custody": row.name,
					"custody_warehouse": row.custody_warehouse,
					"item_code": item["item_code"],
					"loaded": item["loaded"],
					"sold": item["sold"],
					"returned": item["returned"],
					"on_hand": item["on_hand"],
					"rate": item["rate"],
					"value": item["value"],
				}
			)
	return rows
