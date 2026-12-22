import frappe
from zoneinfo import ZoneInfo
from frappe import _
from frappe.model.document import Document


class BackupSettings(Document):
	def validate(self):
		if not 1 <= int(self.interval_hours or 0) <= 168:
			frappe.throw(_("الفاصل لازم يكون من ساعة إلى 168 ساعة."))
		if not 1 <= int(self.backup_count or 0) <= 365:
			frappe.throw(_("عدد النسخ المحتفظ بها لازم يكون من 1 إلى 365."))
		try:
			ZoneInfo(self.backup_timezone or "")
		except (KeyError, ValueError):
			frappe.throw(_("اكتب اسم منطقة زمنية صالحًا، مثل Africa/Cairo."))
		folder = (self.drive_folder or "").strip().strip("/")
		if not folder or any(part in (".", "..") for part in folder.split("/")):
			frappe.throw(_("اكتب اسم مجلد Google Drive صالحًا، من غير مسارات نسبية."))
		self.drive_folder = folder
