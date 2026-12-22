import frappe
from frappe.model.document import Document

from eta_compliance.client import PRODUCTION, SANDBOX


class ETASettings(Document):
	def validate(self):
		defaults = PRODUCTION if self.environment == "Production" else SANDBOX

		# Switching environment must not leave the other environment's URLs behind.
		if not self.identity_url or self._belongs_to_other_environment(self.identity_url, defaults["identity_url"]):
			self.identity_url = defaults["identity_url"]
		if not self.api_url or self._belongs_to_other_environment(self.api_url, defaults["api_url"]):
			self.api_url = defaults["api_url"]

		for field in ("identity_url", "api_url"):
			value = self.get(field) or ""
			if not value.startswith("https://"):
				frappe.throw(f"العنوان {field} لازم يبدأ بـ https://")

		self.api_url = self.api_url.rstrip("/")
		if self.max_retries is None or self.max_retries < 0:
			self.max_retries = 3

	def on_update(self):
		frappe.clear_cache(doctype=self.doctype)

	@staticmethod
	def _belongs_to_other_environment(url, default_url):
		"""True when the stored URL is the *other* environment's known host."""
		known = {PRODUCTION["identity_url"], PRODUCTION["api_url"], SANDBOX["identity_url"], SANDBOX["api_url"]}
		others = known - {default_url}
		return any(url.rstrip("/").startswith(candidate.rstrip("/")) for candidate in others)
