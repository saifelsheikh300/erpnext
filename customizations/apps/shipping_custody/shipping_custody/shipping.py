"""Shipment side: the shipping expense, the invoice charge and status changes.

The expense is posted once, with the shipment: debit the shipping expense
account, credit the shipping company's payable. The monthly settlement then
pays that payable with one Payment Entry, so a cost is never posted twice.
"""

import frappe
from frappe import _
from frappe.utils import flt, nowdate

from shipping_custody.utils import (
	COMPANY_DOCTYPE,
	SETTINGS_DOCTYPE,
	SHIPMENT_DOCTYPE,
	SALES_DOCTYPES,
	STATUSES,
	STATUS_DELIVERED,
	STATUS_RETURNED,
)


def company_accounts(shipping_company):
	"""The supplier and expense account a shipping company is booked against."""
	row = frappe.db.get_value(
		COMPANY_DOCTYPE, shipping_company, ["supplier", "expense_account"], as_dict=True
	)
	if not row:
		frappe.throw(_("شركة الشحن {0} مش موجودة.").format(shipping_company))
	return row.supplier, row.expense_account


def reference_details(reference_doctype, reference_name):
	"""Company, customer and total of the sales document a shipment carries."""
	if not (reference_doctype and reference_name):
		return {}
	if reference_doctype not in SALES_DOCTYPES:
		return {}
	if not frappe.db.exists(reference_doctype, reference_name):
		frappe.throw(_("المستند {0} {1} مش موجود.").format(reference_doctype, reference_name))
	doc = frappe.db.get_value(
		reference_doctype, reference_name, ["company", "customer", "grand_total"], as_dict=True
	)
	return {"company": doc.company, "customer": doc.customer, "invoice_value": flt(doc.grand_total)}


def post_expense(shipment):
	"""Debit the shipping expense, credit the company's payable. Once."""
	if shipment.journal_entry:
		return shipment.journal_entry
	if flt(shipment.cost) <= 0:
		return None

	settings = frappe.get_cached_doc(SETTINGS_DOCTYPE)
	if not settings.accrue_per_shipment:
		return None

	supplier, account = company_accounts(shipment.shipping_company)
	expense_account = shipment.expense_account or account or settings.shipping_expense_account
	if not expense_account:
		frappe.throw(
			_("حدد حساب مصروف الشحن في شركة الشحن {0} أو في إعدادات الشحن.").format(
				shipment.shipping_company
			)
		)
	if not supplier:
		frappe.throw(
			_("شركة الشحن {0} مش مربوطة بمورد، فمفيش حساب دفعات يتسجل عليه.").format(
				shipment.shipping_company
			)
		)

	from erpnext.accounts.party import get_party_account

	payable = get_party_account("Supplier", supplier, shipment.company)
	company = frappe.get_cached_doc("Company", shipment.company)
	cost_center = settings.cost_center or company.cost_center

	journal = frappe.new_doc("Journal Entry")
	journal.voucher_type = "Journal Entry"
	journal.company = shipment.company
	journal.posting_date = shipment.posting_date or nowdate()
	journal.user_remark = _("مصروف شحن {0} — شركة {1}").format(
		shipment.name, shipment.shipping_company
	)
	journal.append(
		"accounts",
		{
			"account": expense_account,
			"debit_in_account_currency": flt(shipment.cost),
			"cost_center": cost_center,
			"user_remark": shipment.reference_name or "",
		},
	)
	journal.append(
		"accounts",
		{
			"account": payable,
			"credit_in_account_currency": flt(shipment.cost),
			"party_type": "Supplier",
			"party": supplier,
			"cost_center": cost_center,
			"user_remark": shipment.name,
		},
	)
	journal.flags.ignore_permissions = True
	journal.insert()
	journal.submit()
	return journal.name


def reverse_expense(shipment):
	"""Take the expense back when the shipment is cancelled."""
	if not shipment.journal_entry:
		return
	journal = frappe.get_doc("Journal Entry", shipment.journal_entry)
	if journal.docstatus == 1:
		journal.flags.ignore_permissions = True
		journal.cancel()


def add_invoice_charge(shipment):
	"""Put the shipping cost on the sales invoice as an actual charge. Once.

	Only a draft invoice can take a new charge. A submitted invoice is left
	alone: correcting it is a credit note, and that is the user's call.
	"""
	if not shipment.bill_to_customer:
		return None
	if shipment.reference_doctype != "Sales Invoice" or not shipment.reference_name:
		return None
	invoice = frappe.get_doc("Sales Invoice", shipment.reference_name)
	if invoice.docstatus != 0:
		return None

	for row in invoice.get("taxes") or []:
		if row.get("charge_type") == "Actual" and row.get("description") == _("شحن {0}").format(
			shipment.name
		):
			return invoice.name

	invoice.append(
		"taxes",
		{
			"charge_type": "Actual",
			"account_head": shipment.expense_account,
			"description": _("شحن {0}").format(shipment.name),
			"tax_amount": flt(shipment.cost),
			"cost_center": invoice.get("cost_center"),
		},
	)
	invoice.flags.ignore_permissions = True
	invoice.save()
	return invoice.name


def drop_invoice_charge(shipment):
	"""Remove the charge we added, when the shipment is cancelled."""
	if not shipment.bill_to_customer:
		return
	if shipment.reference_doctype != "Sales Invoice" or not shipment.reference_name:
		return
	if not frappe.db.exists("Sales Invoice", shipment.reference_name):
		return
	invoice = frappe.get_doc("Sales Invoice", shipment.reference_name)
	if invoice.docstatus != 0:
		return
	keep = [
		row
		for row in invoice.get("taxes") or []
		if not (
			row.get("charge_type") == "Actual"
			and row.get("description") == _("شحن {0}").format(shipment.name)
		)
	]
	if len(keep) == len(invoice.get("taxes") or []):
		return
	invoice.set("taxes", keep)
	invoice.flags.ignore_permissions = True
	invoice.save()


@frappe.whitelist()
def set_status(name, status, when=None):
	"""Move a submitted shipment along, and leave a line in its timeline."""
	if status not in STATUSES:
		frappe.throw(_("حالة غير معروفة: {0}").format(status))

	doc = frappe.get_doc(SHIPMENT_DOCTYPE, name)
	doc.check_permission("write")
	old = doc.status
	if old == status:
		return {"status": status}

	doc.db_set("status", status)
	if status == STATUS_DELIVERED:
		doc.db_set("delivered_on", when or nowdate())
	elif status == STATUS_RETURNED:
		doc.db_set("returned_on", when or nowdate())
	doc.add_comment("Info", _("الحالة اتغيرت من {0} لـ {1}").format(old, status))
	return {"status": status, "was": old}
