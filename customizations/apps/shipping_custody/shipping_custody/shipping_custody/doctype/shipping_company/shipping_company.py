from frappe.model.document import Document

from shipping_custody.utils import get_settings


class ShippingCompany(Document):
	def validate(self):
		if not self.expense_account:
			self.expense_account = get_settings().shipping_expense_account
