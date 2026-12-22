"""One settings row per company: the accounts a cheque or a distribution touches.

The accounts are configuration. This app never picks an account on its own: it
reads them here, falls back to the company's own default receivable/payable
account where that default exists, and refuses to post with a message naming the
empty field otherwise.
"""

import frappe
from frappe.model.document import Document

from accounting_extras import accounts
from accounting_extras.utils import AccountingExtrasError

ACCOUNT_FIELDS = (
	("cheque_receivable_account", "حساب مديونية العملاء للشيكات"),
	("cheque_payable_account", "حساب مديونية الموردين للشيكات"),
	("collection_bank_account", "الحساب البنكي للتحصيل"),
	("payment_bank_account", "الحساب البنكي للشيكات الصادرة"),
	("return_fees_account", "حساب مصروف رسوم الارتجاع"),
	("retained_earnings_account", "حساب الأرباح المحتجزة"),
	("default_partner_equity_account", "حساب حقوق الملكية الافتراضي"),
)


class AccountingExtrasSettings(Document):
	def validate(self):
		if not self.company:
			raise AccountingExtrasError("اختار الشركة.")
		for fieldname, label in ACCOUNT_FIELDS:
			account = self.get(fieldname)
			if account:
				accounts.check_account(account, self.company, label)
		if self.cost_center:
			company = frappe.db.get_value("Cost Center", self.cost_center, "company")
			if company and company != self.company:
				raise AccountingExtrasError(
					"مركز التكلفة «{}» بتاع شركة «{}» مش «{}».".format(
						self.cost_center, company, self.company
					)
				)
