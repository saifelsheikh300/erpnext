"""Custody side: loading stock on a rep, reading its state, and settling it.

Loading is a Material Transfer from the source warehouse to the rep's custody
warehouse. Settling moves back what came back, issues what went missing and
receives what turned up extra. Each document keeps the name of the Stock Entry
it made, so nothing is posted twice.
"""

import frappe
from frappe import _
from frappe.utils import flt, getdate, nowdate

from shipping_custody.utils import (
	CUSTODY_DOCTYPE,
	SALES_DOCTYPES,
	SETTINGS_DOCTYPE,
	CustodyError,
	custody_state,
	money,
	returned_fits,
)


def _stock_entry(custody, entry_type, rows, remarks, expense_account=None):
	if not rows:
		return None

	entry = frappe.new_doc("Stock Entry")
	entry.stock_entry_type = entry_type
	entry.purpose = entry_type
	entry.company = custody.company
	entry.posting_date = nowdate()
	entry.set_posting_time = 1
	entry.remarks = remarks
	if expense_account:
		entry.expense_account = expense_account
	for row in rows:
		entry.append("items", row)
	entry.flags.ignore_permissions = True
	entry.insert()
	entry.submit()
	return entry.name


def load_stock(custody):
	"""Material Transfer: source warehouse -> the rep's custody warehouse."""
	if custody.load_stock_entry:
		return custody.load_stock_entry

	rows = [
		{
			"item_code": row.item_code,
			"qty": flt(row.qty),
			"uom": row.uom,
			"stock_uom": row.stock_uom or row.uom,
			"conversion_factor": flt(row.conversion_factor) or 1,
			"s_warehouse": custody.source_warehouse,
			"t_warehouse": custody.custody_warehouse,
		}
		for row in custody.items
		if flt(row.qty) > 0
	]
	if not rows:
		frappe.throw(_("العهدة مفيهاش أصناف بكمية."))

	return _stock_entry(
		custody,
		"Material Transfer",
		rows,
		_("تحميل عهدة {0} — {1}").format(custody.name, custody.sales_person),
	)


def unload_stock(custody):
	"""Cancel the loading entry when the custody is cancelled."""
	if not custody.load_stock_entry:
		return
	entry = frappe.get_doc("Stock Entry", custody.load_stock_entry)
	if entry.docstatus == 1:
		entry.flags.ignore_permissions = True
		entry.cancel()


def sold_quantities(custody):
	"""What left the custody warehouse through a sales document, per item."""
	rows = frappe.db.sql(
		"""
		select item_code, sum(actual_qty) as qty
		from `tabStock Ledger Entry`
		where warehouse = %s
			and voucher_type in %s
			and is_cancelled = 0
			and posting_date >= %s
		group by item_code
		""",
		(custody.custody_warehouse, SALES_DOCTYPES, getdate(custody.posting_date)),
		as_dict=True,
	)
	return {row.item_code: money(-flt(row.qty)) for row in rows}


def actual_quantities(custody):
	"""What the custody warehouse holds right now, per item."""
	rows = frappe.db.sql(
		"""
		select item_code, sum(actual_qty) as qty
		from `tabBin`
		where warehouse = %s
		group by item_code
		""",
		(custody.custody_warehouse,),
		as_dict=True,
	)
	return {row.item_code: money(row.qty) for row in rows}


def state(custody):
	"""One row per loaded item: sold, returned, expected, on the shelf, and the gap."""
	sold = sold_quantities(custody)
	actual = actual_quantities(custody)
	rows = []
	for row in custody.items:
		# The shortage and the overage are what the paperwork says, not what the
		# shelf says: loaded minus sold minus returned. The shelf is shown next to
		# it so a count that does not match is visible before the user settles.
		counted = custody_state(row.qty, sold.get(row.item_code, 0), row.returned_qty)
		rows.append(
			{
				"item_code": row.item_code,
				"item_name": row.item_name,
				"uom": row.uom,
				"loaded": money(row.qty),
				"sold": money(sold.get(row.item_code, 0)),
				"returned": money(row.returned_qty),
				"on_hand": money(actual.get(row.item_code, 0)),
				"expected": counted["expected"],
				"shortage": counted["shortage"],
				"overage": counted["overage"],
				"rate": money(row.rate),
				"value": money(actual.get(row.item_code, 0) * flt(row.rate)),
			}
		)
	return rows


@frappe.whitelist()
def get_state(custody):
	doc = frappe.get_doc(CUSTODY_DOCTYPE, custody)
	doc.check_permission("read")
	return state(doc)


@frappe.whitelist()
def settle(custody, returned=None):
	"""Settle a loaded custody: returns, shortage and overage, in one go.

	`returned` is a dict of item_code -> quantity the rep brought back. What is
	missing against the shelf is issued as a shortage; what is extra is received.
	"""
	doc = frappe.get_doc(CUSTODY_DOCTYPE, custody)
	doc.check_permission("write")
	if doc.docstatus != 1:
		frappe.throw(_("العهدة لازم تكون محمّلة (مرحّلة) قبل التسوية."))
	if doc.settled:
		frappe.throw(_("العهدة {0} متسوّية بالفعل في {1}.").format(doc.name, doc.settled_on))

	returned = frappe.parse_json(returned) if isinstance(returned, str) else (returned or {})
	rows = state(doc)

	too_much = [
		row["item_code"]
		for row in rows
		if not returned_fits(row["loaded"], row["sold"], flt(returned.get(row["item_code"], 0)))
	]
	if too_much:
		frappe.throw(
			_("مرتجع أكتر من المحمّل في: {0}").format("، ".join(too_much)), CustodyError
		)

	settings = frappe.get_cached_doc(SETTINGS_DOCTYPE)
	back_rows, short_rows, extra_rows = [], [], []
	sold = sold_quantities(doc)
	for item in doc.items:
		qty_back = flt(returned.get(item.item_code, 0))
		frappe.db.set_value(
			"Rep Custody Item",
			item.name,
			{"returned_qty": qty_back, "sold_qty": money(sold.get(item.item_code, 0))},
		)
		item.returned_qty = qty_back
		item.sold_qty = money(sold.get(item.item_code, 0))
	for row in rows:
		qty_back = flt(returned.get(row["item_code"], 0))
		if qty_back:
			back_rows.append(
				{
					"item_code": row["item_code"],
					"qty": qty_back,
					"uom": row["uom"],
					"s_warehouse": doc.custody_warehouse,
					"t_warehouse": doc.source_warehouse,
				}
			)
		if row["shortage"]:
			short_rows.append(
				{
					"item_code": row["item_code"],
					"qty": row["shortage"],
					"uom": row["uom"],
					"s_warehouse": doc.custody_warehouse,
				}
			)
		if row["overage"]:
			extra_rows.append(
				{
					"item_code": row["item_code"],
					"qty": row["overage"],
					"uom": row["uom"],
					"t_warehouse": doc.source_warehouse,
					"basic_rate": flt(row["rate"]),
				}
			)

	doc.db_set("return_stock_entry", _stock_entry(
		doc, "Material Transfer", back_rows, _("مرتجع عهدة {0}").format(doc.name)
	))
	doc.db_set("shortage_stock_entry", _stock_entry(
		doc,
		"Material Issue",
		short_rows,
		_("عجز عهدة {0}").format(doc.name),
		expense_account=settings.custody_shortage_account,
	))
	doc.db_set("overage_stock_entry", _stock_entry(
		doc, "Material Receipt", extra_rows, _("زيادة عهدة {0}").format(doc.name)
	))
	doc.db_set("settled", 1)
	doc.db_set("settled_on", nowdate())
	doc.add_comment(
		"Info",
		_("اتسوّت: مرتجع {0}، عجز {1}، زيادة {2}").format(
			money(sum(row["qty"] for row in back_rows)),
			money(sum(row["qty"] for row in short_rows)),
			money(sum(row["qty"] for row in extra_rows)),
		),
	)
	return {
		"returned": money(sum(row["qty"] for row in back_rows)),
		"shortage": money(sum(row["qty"] for row in short_rows)),
		"overage": money(sum(row["qty"] for row in extra_rows)),
	}
