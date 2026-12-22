"""حقوق الملكية لكل شريك حتى تاريخ معيّن.

For each partner the report reads the ledger balance of their own accounts:

- capital balance: credits minus debits on the capital account,
- profit balance: the same on the profit-share account, when it is a different one,
- drawings: debits minus credits on the drawings account, shown as a deduction.

Net equity is capital plus profit minus drawings. The "distributed profit" column
is there to show how much of the profit the partner has already been allocated; it
is not added again, because the distribution entry already credits the partner's
own account.

A partner whose accounts are not set up shows zero balances and an empty account
column, so the gap is visible instead of being spread over other partners.
"""

import frappe
from frappe.utils import flt, getdate, nowdate


def execute(filters=None):
	filters = frappe._dict(filters or {})
	if not filters.company:
		frappe.throw("اختار الشركة الأول.")
	as_of = getdate(filters.as_of_date) if filters.as_of_date else getdate(nowdate())

	partners = frappe.get_all(
		"Partner",
		filters={"company": filters.company},
		fields=[
			"name",
			"partner_name",
			"ownership_percentage",
			"active",
			"capital_account",
			"profit_share_account",
			"drawings_account",
		],
		order_by="creation asc",
	)

	balances = account_balances(filters.company, as_of, partners)
	distributions = distributed_profit(filters.company, as_of)

	data = []
	total_equity = 0.0
	for partner in partners:
		capital = balance(balances, partner.capital_account)
		profit = balance(balances, partner.profit_share_account)
		if partner.profit_share_account and partner.profit_share_account == partner.capital_account:
			profit = 0.0
		drawings = -balance(balances, partner.drawings_account)
		net_equity = flt(capital + profit - drawings)
		total_equity += net_equity
		data.append(
			{
				"partner": partner.name,
				"partner_name": partner.partner_name,
				"active": partner.active,
				"ownership_percentage": flt(partner.ownership_percentage),
				"capital_account": partner.capital_account or "",
				"capital_balance": flt(capital),
				"profit_balance": flt(profit),
				"distributed_profit": flt(distributions.get(partner.name, 0)),
				"drawings": flt(drawings),
				"net_equity": net_equity,
				"share_of_total": 0.0,
			}
		)

	for row in data:
		row["share_of_total"] = round(row["net_equity"] / total_equity * 100, 2) if total_equity else 0.0

	columns = [
		{"label": "الشريك", "fieldname": "partner", "fieldtype": "Link", "options": "Partner", "width": 130},
		{"label": "الاسم", "fieldname": "partner_name", "fieldtype": "Data", "width": 170},
		{"label": "نشط", "fieldname": "active", "fieldtype": "Check", "width": 60},
		{"label": "نسبة الملكية %", "fieldname": "ownership_percentage", "fieldtype": "Percent", "width": 110},
		{"label": "حساب رأس المال", "fieldname": "capital_account", "fieldtype": "Link", "options": "Account", "width": 180},
		{"label": "رصيد رأس المال", "fieldname": "capital_balance", "fieldtype": "Currency", "width": 130},
		{"label": "رصيد حساب الأرباح", "fieldname": "profit_balance", "fieldtype": "Currency", "width": 140},
		{"label": "أرباح موزعة (مسجلة)", "fieldname": "distributed_profit", "fieldtype": "Currency", "width": 150},
		{"label": "المسحوبات", "fieldname": "drawings", "fieldtype": "Currency", "width": 120},
		{"label": "صافي الحقوق", "fieldname": "net_equity", "fieldtype": "Currency", "width": 130},
		{"label": "من إجمالي الحقوق %", "fieldname": "share_of_total", "fieldtype": "Percent", "width": 140},
	]
	return columns, data


def account_balances(company, as_of, partners):
	"""Ledger debit and credit per account, up to the date, for the partners' accounts."""
	accounts = set()
	for partner in partners:
		for fieldname in ("capital_account", "profit_share_account", "drawings_account"):
			if partner.get(fieldname):
				accounts.add(partner.get(fieldname))
	if not accounts:
		return {}

	rows = frappe.db.sql(
		"""
		select account, sum(debit) as debit, sum(credit) as credit
		from `tabGL Entry`
		where company = %(company)s
			and is_cancelled = 0
			and posting_date <= %(as_of)s
			and account in %(accounts)s
		group by account
		""",
		{"company": company, "as_of": as_of, "accounts": tuple(accounts)},
		as_dict=True,
	)
	return {row.account: {"debit": flt(row.debit), "credit": flt(row.credit)} for row in rows}


def balance(balances, account):
	"""Credit minus debit: the equity balance of one account."""
	if not account:
		return 0.0
	row = balances.get(account) or {}
	return flt(row.get("credit")) - flt(row.get("debit"))


def distributed_profit(company, as_of):
	"""How much of the profit each partner was already allocated, per the distributions."""
	rows = frappe.db.sql(
		"""
		select ps.partner, sum(ps.share_amount) as amount
		from `tabProfit Share` ps
		inner join `tabProfit Distribution` pd on pd.name = ps.parent
		where pd.docstatus = 1
			and pd.company = %(company)s
			and pd.distribution_date <= %(as_of)s
		group by ps.partner
		""",
		{"company": company, "as_of": as_of},
		as_dict=True,
	)
	return {row.partner: flt(row.amount) for row in rows}
