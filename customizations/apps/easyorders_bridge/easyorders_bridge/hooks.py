app_name = "easyorders_bridge"
app_title = "EasyOrders Bridge"
app_publisher = "Saif"
app_description = "EasyOrders <-> ERPNext: orders in, stock out"
app_email = "saif@example.com"
app_license = "mit"

# Required apps
# ------------------
required_apps = ["frappe/erpnext"]

# Document Events
# ---------------
# A stock movement marks its item, and the scheduler pushes it to EasyOrders.
doc_events = {
	"Stock Ledger Entry": {
		"after_insert": "easyorders_bridge.stock.on_stock_ledger_entry",
	},
}

# Scheduled Tasks
# ---------------
scheduler_events = {
	"cron": {
		# Every 15 minutes: push the stock of the items that moved since the last run.
		"*/15 * * * *": ["easyorders_bridge.tasks.push_dirty_stock"],
	},
	"daily_long": [
		"easyorders_bridge.tasks.daily_housekeeping",
	],
}

# Google Drive steps
# ------------------
# A button on the Google Drive and Google Settings forms that walks through the
# whole Google Cloud setup, with the exact redirect URI this site sends.
doctype_js = {
	"Google Drive": "public/js/google_drive_steps.js",
	"Google Settings": "public/js/google_drive_steps.js",
}

# Desk sidebar animation
app_include_css = ["sidebar_animation.bundle.css"]
app_include_js = ["sidebar_animation.bundle.js"]
