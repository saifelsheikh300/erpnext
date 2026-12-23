import frappe
from frappe import _
from frappe.model.document import Document
from frappe.utils import cint


class EOBridgeSettings(Document):
	def validate(self):
		if self.enabled:
			if not self.company:
				frappe.throw(_("EO Bridge Settings: اختر الشركة قبل التفعيل"))
			if not self.warehouse:
				frappe.throw(_("EO Bridge Settings: اختر المخزن الافتراضي قبل التفعيل"))

		if self.warehouse and self.company:
			warehouse_company = frappe.db.get_value("Warehouse", self.warehouse, "company")
			if warehouse_company and warehouse_company != self.company:
				frappe.throw(
					_("EO Bridge Settings: المخزن {0} تابع لشركة {1} مش {2}").format(
						self.warehouse, warehouse_company, self.company
					)
				)

		if self.sync_hour is not None and not (0 <= cint(self.sync_hour) <= 23):
			frappe.throw(_("EO Bridge Settings: ساعة المزامنة لازم تكون بين 0 و23"))

		if self.sync_enabled:
			if not self.warehouse:
				frappe.throw(_("EO Bridge Settings: اختر المخزن قبل تشغيل مزامنة الكميات"))
			if not self.eo_api_key:
				frappe.msgprint(
					_("مزامنة الكميات محتاجة مفتاح API بصلاحية products:update. المفتاح الحالي للقراءة فقط."),
					indicator="orange",
					alert=True,
				)

		if self.auto_item:
			frappe.msgprint(
				_("إنشاء الأصناف التلقائي مفعّل. القرار المعتمد كان إقفاله: الأصناف غير المطابقة تتحجز للفحص."),
				indicator="red",
				alert=True,
			)
