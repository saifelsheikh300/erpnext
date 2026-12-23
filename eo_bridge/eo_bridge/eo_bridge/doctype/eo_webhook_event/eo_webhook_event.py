import frappe
from frappe.model.document import Document


class EOWebhookEvent(Document):
	def before_insert(self):
		if not self.received_at:
			self.received_at = frappe.utils.now_datetime()
