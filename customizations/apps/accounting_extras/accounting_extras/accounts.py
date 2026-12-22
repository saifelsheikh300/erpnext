"""Account lookups and the one place this app builds a journal entry.

Every entry is checked for balance here before it is submitted, so a wrong
amount fails loudly instead of landing in the ledger.
"""

import frappe
from frappe.utils import flt, getdate

from accounting_extras.calc import CalcError, assert_balanced
from accounting_extras.utils import AccountingExtrasError

# The company's own default accounts. Falling back to these is not a guess: it is
# the account the company itself is configured to use for receivables/payables.
COMPANY_ACCOUNT_FIELDS = {
	"receivable": "default_receivable_account",
	"payable": "default_payable_account",
}


def company_default_account(company, kind):
	field = COMPANY_ACCOUNT_FIELDS[kind]
	account = frappe.db.get_value("Company", company, field)
	if not account:
		raise AccountingExtrasError(
			"الشركة «{}» مالهاش «{}» في بياناتها. ظبطه في Company، أو حط الحساب في "
			"Accounting Extras Settings.".format(company, field)
		)
	return account


def receivable_account(settings):
	"""Where an incoming cheque settles the customer's invoice."""
	return settings.cheque_receivable_account or company_default_account(settings.company, "receivable")


def payable_account(settings):
	"""Where an outgoing cheque settles the supplier's invoice."""
	return settings.cheque_payable_account or company_default_account(settings.company, "payable")


def check_account(account, company, what):
	"""The account exists, belongs to this company, and is not a group."""
	row = frappe.db.get_value("Account", account, ["company", "is_group"], as_dict=True)
	if not row:
		raise AccountingExtrasError("الحساب «{}» اللي في «{}» مش موجود.".format(account, what))
	if row.company != company:
		raise AccountingExtrasError(
			"الحساب «{}» اللي في «{}» بتاع شركة «{}» مش «{}».".format(account, what, row.company, company)
		)
	if row.is_group:
		raise AccountingExtrasError("الحساب «{}» اللي في «{}» حساب مجموعة، مش حساب بيتترحّل عليه.".format(account, what))
	return account


def gl_rows_of(voucher_type, voucher_no):
	"""The ledger rows a posted voucher left behind."""
	return frappe.get_all(
		"GL Entry",
		filters={"voucher_type": voucher_type, "voucher_no": voucher_no, "is_cancelled": 0},
		fields=["account", "party_type", "party", "cost_center", "debit", "credit"],
		order_by="idx asc",
	)


def post_journal_entry(
	company,
	posting_date,
	rows,
	remark,
	cheque_no="",
	cheque_date=None,
	cost_center="",
):
	"""Balance-check, insert and submit one Journal Entry. Returns the document."""
	try:
		totals = assert_balanced(rows)
	except CalcError as exc:
		raise AccountingExtrasError(str(exc)) from exc
	entry = frappe.new_doc("Journal Entry")
	entry.voucher_type = "Journal Entry"
	entry.company = company
	entry.posting_date = getdate(posting_date)
	entry.user_remark = "{} (مدين {} / دائن {})".format(remark, totals["debit"], totals["credit"])
	if cheque_no:
		entry.cheque_no = cheque_no
	if cheque_date:
		entry.cheque_date = getdate(cheque_date)

	for row in rows:
		entry.append(
			"accounts",
			{
				"account": row["account"],
				"debit_in_account_currency": flt(row.get("debit_in_account_currency")),
				"credit_in_account_currency": flt(row.get("credit_in_account_currency")),
				"party_type": row.get("party_type") or None,
				"party": row.get("party") or None,
				"cost_center": row.get("cost_center") or cost_center or None,
			},
		)

	entry.flags.ignore_permissions = True
	entry.insert()
	entry.submit()
	return entry
