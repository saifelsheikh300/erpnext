app_name = "eta_compliance"
app_title = "ETA Compliance"
app_publisher = "Saif"
app_description = "الفاتورة الإلكترونية المصرية (ETA): توقيع وإرسال فواتير ERPNext لمصلحة الضرائب"
app_email = "saif@example.com"
app_license = "mit"

# Required apps
# ------------------
required_apps = ["frappe/erpnext"]

# Document Events
# ---------------
# Every submitted invoice can be signed and sent to ETA. The switch lives in
# ETA Settings (auto_send_on_submit), so a site that is not registered yet
# behaves exactly like a stock ERPNext.
doc_events = {
	"Sales Invoice": {
		"on_submit": "eta_compliance.api.auto_send",
		"on_cancel": "eta_compliance.api.on_invoice_cancel",
	},
	"POS Invoice": {
		"on_submit": "eta_compliance.api.auto_send",
		"on_cancel": "eta_compliance.api.on_invoice_cancel",
	},
}

# The "Send to ETA" button and the status strip on both invoice forms.
doctype_js = {
	"Sales Invoice": "public/js/sales_invoice.js",
	"POS Invoice": "public/js/pos_invoice.js",
}

# Scheduled Tasks
# ---------------
scheduler_events = {
	"cron": {
		# Every 30 minutes: ask ETA about documents that are still "submitted".
		"*/30 * * * *": ["eta_compliance.tasks.poll_pending"],
	},
}

# Custom fields shipped with the app (created on migrate).
fixtures = [
	{"dt": "Custom Field", "filters": [["module", "=", "ETA Compliance"]]},
]
