"""Distributing a period's profit over the partners.

The net profit of the period comes from the ledger (income minus expense for the
period) or is typed by hand. The amount that is actually distributed is split by
ownership percentage and posted as one Journal Entry: the retained earnings
account is debited with the total, and each partner's equity account is credited
with their share. Both sides come from the same total and the entry is checked
again before it is submitted, so it always balances.

Which accounts are used is configuration, not a guess: the retained earnings
account comes from Accounting Extras Settings, and a partner's account from the
Partner record. Nothing is posted while either is missing.
"""

import frappe
from frappe.model.document import Document
from frappe.utils import flt, getdate

from accounting_extras import accounts
from accounting_extras.calc import CalcError, allocate, assert_balanced, shares_total
from accounting_extras.utils import AccountingExtrasError, get_settings, require_account

PROFIT_SQL = """
	select acc.root_type, sum(gl.debit) as debit, sum(gl.credit) as credit
	from `tabGL Entry` gl
	join `tabAccount` acc on acc.name = gl.account
	where gl.company = %(company)s
		and gl.posting_date between %(from_date)s and %(to_date)s
		and gl.is_cancelled = 0
		and acc.is_group = 0
		and acc.root_type in ('Income', 'Expense')
	group by acc.root_type
"""


class ProfitDistribution(Document):
	def validate(self):
		self.validate_period()
		self.validate_duplicate()
		self.set_profit()
		self.fill_partners()
		self.calculate_shares()

	def validate_period(self):
		if getdate(self.from_date) > getdate(self.to_date):
			raise AccountingExtrasError("«من تاريخ» بعد «إلى تاريخ».")
		if getdate(self.distribution_date) < getdate(self.to_date):
			raise AccountingExtrasError(
				"تاريخ التوزيع مينفعش يكون قبل نهاية الفترة اللي بتتحسب عليها."
			)

	def validate_duplicate(self):
		"""One distribution per company per period: a second one is a mistake."""
		duplicate = frappe.db.get_value(
			"Profit Distribution",
			{
				"company": self.company,
				"from_date": self.from_date,
				"to_date": self.to_date,
				"docstatus": 1,
				"name": ("!=", self.name),
			},
			"name",
		)
		if duplicate:
			raise AccountingExtrasError(
				"في توزيع أرباح معتمد لنفس الفترة على نفس الشركة: {}. الغيه الأول لو ده غلط.".format(duplicate)
			)

	def set_profit(self):
		if self.profit_source == "Manual":
			self.net_profit = flt(self.net_profit)
		else:
			self.net_profit = flt(self.period_profit())
		if self.net_profit <= 0:
			raise AccountingExtrasError(
				"صافي ربح الفترة {} — مفيش حاجة تتوزع. راجع الفترة أو استخدم الإدخال اليدوي.".format(
					self.net_profit
				)
			)
		if not flt(self.distributed_amount):
			self.distributed_amount = flt(self.net_profit)
		if flt(self.distributed_amount) > flt(self.net_profit) + 0.005:
			raise AccountingExtrasError(
				"المبلغ الموزّع أكبر من صافي الربح ({} > {}).".format(
					flt(self.distributed_amount), flt(self.net_profit)
				)
			)
		if flt(self.distributed_amount) <= 0:
			raise AccountingExtrasError("المبلغ الموزّع لازم يكون أكبر من صفر.")
		self.undistributed_amount = flt(self.net_profit) - flt(self.distributed_amount)

	def period_profit(self):
		"""Income minus expense for the period, read from the ledger."""
		rows = frappe.db.sql(
			PROFIT_SQL,
			{"company": self.company, "from_date": self.from_date, "to_date": self.to_date},
			as_dict=True,
		)
		totals = {row.root_type: row for row in rows}
		income = totals.get("Income")
		expense = totals.get("Expense")
		income_amount = (flt(income.credit) - flt(income.debit)) if income else 0
		expense_amount = (flt(expense.debit) - flt(expense.credit)) if expense else 0
		return income_amount - expense_amount

	def fill_partners(self):
		"""Start from the company's active partners; the rows are the snapshot."""
		if not self.partners:
			for partner in frappe.get_all(
				"Partner",
				filters={"company": self.company, "active": 1},
				fields=["name", "ownership_percentage"],
				order_by="creation asc",
			):
				self.append("partners", {"partner": partner.name})
		for row in self.partners:
			partner = frappe.get_doc("Partner", row.partner)
			if partner.company != self.company:
				raise AccountingExtrasError(
					"الشريك «{}» على شركة «{}» مش «{}».".format(
						partner.partner_name, partner.company, self.company
					)
				)
			row.ownership_percentage = flt(partner.ownership_percentage)
			row.equity_account = self.partner_account(partner)

	def partner_account(self, partner):
		"""The account a partner's share is credited to, or a message saying what is missing."""
		settings = get_settings(self.company)
		account = (
			partner.profit_share_account
			or partner.capital_account
			or settings.default_partner_equity_account
		)
		if not account:
			raise AccountingExtrasError(
				"الشريك «{}» مفيش له حساب أرباح ولا حساب رأس مال، ومفيش حساب افتراضي في "
				"Accounting Extras Settings.".format(partner.partner_name)
			)
		return accounts.check_account(account, self.company, "بطاقة الشريك «{}»".format(partner.partner_name))

	def calculate_shares(self):
		try:
			rows = allocate(
				self.distributed_amount,
				[
					{"partner": row.partner, "percentage": flt(row.ownership_percentage)}
					for row in self.partners
				],
			)
		except CalcError as exc:
			raise AccountingExtrasError(str(exc)) from exc
		for child, row in zip(self.partners, rows, strict=True):
			child.share_amount = row["share_amount"]
		self.total_share = shares_total([{"share_amount": row.share_amount} for row in self.partners])
		if abs(flt(self.total_share) - flt(self.distributed_amount)) > 0.005:
			raise AccountingExtrasError(
				"مجموع الأنصبة {} مش مطابق للمبلغ الموزّع {}.".format(
					flt(self.total_share), flt(self.distributed_amount)
				)
			)

	@frappe.whitelist()
	def compute_profit(self):
		"""Button: read the period's profit from the ledger and split it."""
		self.profit_source = "Ledger"
		self.net_profit = flt(self.period_profit())
		self.distributed_amount = flt(self.net_profit)
		return {"net_profit": self.net_profit}

	def on_submit(self):
		"""One Journal Entry: retained earnings debit, partners' equity credits."""
		frappe.db.get_value("Profit Distribution", self.name, "journal_entry", for_update=True)
		if frappe.db.get_value("Profit Distribution", self.name, "journal_entry"):
			return

		settings = get_settings(self.company)
		rows = [
			{
				"account": require_account(settings, "retained_earnings_account", "توزيع الأرباح"),
				"debit_in_account_currency": flt(self.distributed_amount),
			}
		]
		for row in self.partners:
			rows.append(
				{
					"account": row.equity_account,
					"credit_in_account_currency": flt(row.share_amount),
				}
			)
		assert_balanced(rows)
		entry = accounts.post_journal_entry(
			self.company,
			self.distribution_date,
			rows,
			"توزيع أرباح الفترة {} إلى {} — {}".format(self.from_date, self.to_date, self.name),
			cost_center=settings.cost_center,
		)
		frappe.db.set_value("Profit Distribution", self.name, "journal_entry", entry.name)
		self.journal_entry = entry.name

	def on_cancel(self):
		"""Cancelling the distribution cancels the entry it posted."""
		if not self.journal_entry:
			return
		entry = frappe.get_doc("Journal Entry", self.journal_entry)
		if entry.docstatus == 1:
			entry.flags.ignore_permissions = True
			entry.cancel()
