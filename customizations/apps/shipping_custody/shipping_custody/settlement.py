"""Filling a settlement with the shipments nobody has paid for yet."""

import frappe
from frappe import _
from frappe.utils import getdate

from shipping_custody.utils import SETTLEMENT_DOCTYPE


@frappe.whitelist()
def fetch_shipments(name):
	"""Add this company's unsettled shipments in the period to the settlement."""
	doc = frappe.get_doc(SETTLEMENT_DOCTYPE, name)
	doc.check_permission("write")
	if doc.docstatus != 0:
		frappe.throw(_("التسوية مرحّلة، مش ممكن تتعدل."))
	if not (doc.shipping_company and doc.from_date and doc.to_date):
		frappe.throw(_("حدد شركة الشحن والفترة الأول."))

	rows = frappe.db.sql(
		"""
		select name, cost
		from `tabShipment`
		where docstatus = 1
			and shipping_company = %s
			and posting_date between %s and %s
			and ifnull(settlement, '') = ''
			and cost > 0
		order by posting_date, name
		""",
		(doc.shipping_company, getdate(doc.from_date), getdate(doc.to_date)),
		as_dict=True,
	)
	doc.set("shipments", [])
	for row in rows:
		doc.append("shipments", {"shipment": row.name, "cost": row.cost})
	doc.flags.ignore_permissions = True
	doc.save()
	return {"added": len(rows), "total": doc.total_cost}
