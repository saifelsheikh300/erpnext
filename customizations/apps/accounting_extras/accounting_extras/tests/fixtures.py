"""What the site tests need: a company with its accounts, a party, and a cheque.

The tests never touch a live site: they run inside FrappeTestCase, which rolls
every test back. When the site has no company or no bank account to work with,
the test is skipped with a message instead of failing.
"""

import frappe
from frappe.utils import add_days, flt, nowdate


def prepare_company():
	"""The company to test on, its accounts, and a customer and supplier."""
	company = frappe.db.get_default("company") or frappe.db.get_value("Company", {}, "name")
	if not company:
		return None

	accounts = {
		"receivable": frappe.db.get_value("Company", company, "default_receivable_account"),
		"payable": frappe.db.get_value("Company", company, "default_payable_account"),
		"bank": frappe.db.get_value(
			"Account", {"company": company, "account_type": "Bank", "is_group": 0}, "name"
		),
		"expense": frappe.db.get_value(
			"Account", {"company": company, "root_type": "Expense", "is_group": 0}, "name"
		),
		"equity": frappe.db.get_value(
			"Account", {"company": company, "root_type": "Equity", "is_group": 0}, "name"
		),
	}
	missing = [name for name, value in accounts.items() if not value]
	if missing:
		return {"company": company, "missing": missing}

	return {
		"company": company,
		"accounts": accounts,
		"currency": frappe.db.get_value("Company", company, "default_currency") or "EGP",
	}


def ensure_settings(context):
	"""One settings row for the company, pointing at the accounts the tests use."""
	name = frappe.db.get_value("Accounting Extras Settings", {"company": context["company"]}, "name")
	doc = (
		frappe.get_doc("Accounting Extras Settings", name)
		if name
		else frappe.new_doc("Accounting Extras Settings")
	)
	doc.company = context["company"]
	doc.collection_bank_account = context["accounts"]["bank"]
	doc.payment_bank_account = context["accounts"]["bank"]
	doc.return_fees_account = context["accounts"]["expense"]
	doc.retained_earnings_account = context["accounts"]["equity"]
	doc.default_partner_equity_account = context["accounts"]["equity"]
	doc.flags.ignore_permissions = True
	doc.save()
	return doc


def ensure_party(party_type):
	"""Any party of that type on the site, or a new one for the test."""
	existing = frappe.db.get_value(party_type, {}, "name")
	if existing:
		return existing

	doc = frappe.new_doc(party_type)
	if party_type == "Customer":
		doc.customer_name = "_AE Test Customer"
		doc.customer_type = "Individual"
		doc.customer_group = (
			frappe.db.get_value("Customer Group", {"is_group": 0}, "name") or "All Customer Groups"
		)
		doc.territory = frappe.db.get_value("Territory", {"is_group": 0}, "name") or "All Territories"
	else:
		doc.supplier_name = "_AE Test Supplier"
		doc.supplier_group = (
			frappe.db.get_value("Supplier Group", {"is_group": 0}, "name") or "All Supplier Groups"
		)
	doc.flags.ignore_permissions = True
	doc.insert()
	return doc.name


def make_cheque(context, direction="Incoming", amount=1000, cheque_no=None, due_in_days=5):
	"""A submitted cheque, ready for the lifecycle actions."""
	party_type = "Customer" if direction == "Incoming" else "Supplier"
	cheque = frappe.new_doc("Cheque")
	cheque.direction = direction
	cheque.cheque_no = cheque_no or "AE-T-{}".format(frappe.generate_hash(length=8))
	cheque.cheque_date = nowdate()
	cheque.due_date = add_days(nowdate(), due_in_days)
	cheque.amount = flt(amount)
	cheque.company = context["company"]
	cheque.party_type = party_type
	cheque.party = ensure_party(party_type)
	cheque.flags.ignore_permissions = True
	cheque.insert()
	cheque.submit()
	return cheque


def ledger_totals(voucher_type, voucher_no):
	"""Debit and credit a posted voucher left in the ledger."""
	row = frappe.db.sql(
		"""
		select sum(debit) as debit, sum(credit) as credit
		from `tabGL Entry`
		where voucher_type = %s and voucher_no = %s and is_cancelled = 0
		""",
		(voucher_type, voucher_no),
		as_dict=True,
	)
	return {"debit": flt(row[0].debit) if row else 0.0, "credit": flt(row[0].credit) if row else 0.0}
