import frappe
from frappe.model.document import Document

WEBHOOK_PATH = "/api/method/easyorders_bridge.api.webhook"


class EasyOrdersSettings(Document):
	def validate(self):
		if self.base_url and not str(self.base_url).startswith("https://"):
			frappe.throw("الـ Base URL لازم يبدأ بـ https://")
		if self.redirect_uri and not (
			str(self.redirect_uri).startswith("https://") or "localhost" in str(self.redirect_uri)
		):
			frappe.throw("الـ Redirect URI لازم https (أو localhost وانت بتطوّر).")
		if self.enabled:
			self.webhook_url = frappe.utils.get_url() + WEBHOOK_PATH
