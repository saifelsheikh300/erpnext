"""A partner: an ownership percentage and the accounts their equity lives in."""

import frappe
from frappe.model.document import Document
from frappe.utils import flt

from accounting_extras import accounts
from accounting_extras.utils import AccountingExtrasError

ACCOUNT_FIELDS = (
	("capital_account", "حساب رأس المال"),
	("profit_share_account", "حساب أرباح الشريك"),
	("drawings_account", "حساب المسحوبات"),
)


class Partner(Document):
	def validate(self):
		self.ownership_percentage = flt(self.ownership_percentage)
		if not 0 < self.ownership_percentage <= 100:
			raise AccountingExtrasError("نسبة الملكية لازم تكون أكبر من صفر وأقل من أو تساوي 100.")
		self.validate_accounts()
		self.validate_total()

	def validate_accounts(self):
		for fieldname, label in ACCOUNT_FIELDS:
			account = self.get(fieldname)
			if account:
				accounts.check_account(account, self.company, label)

	def validate_total(self):
		"""The active partners of a company cannot own more than 100% of it."""
		others = frappe.db.sql(
			"""select sum(ownership_percentage) from `tabPartner`
			where company = %s and active = 1 and name != %s""",
			(self.company, self.name or ""),
		)
		total = flt(others[0][0]) if others and others[0] else 0
		if self.active:
			total += flt(self.ownership_percentage)
		if total > 100.005:
			raise AccountingExtrasError(
				"مجموع نسب الشركاء النشطين هيبقى {}% — مينفعش يعدي 100%.".format(round(total, 2))
			)
