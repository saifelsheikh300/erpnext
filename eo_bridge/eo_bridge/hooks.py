app_name = "eo_bridge"
app_title = "EO Bridge"
app_publisher = "Al Sharkawi"
app_description = "EasyOrders to ERPNext bridge: webhook intake, order intake, status sync"
app_email = ""
app_license = "MIT"

required_apps = ["frappe", "erpnext"]

after_install = "eo_bridge.install.after_install"
after_migrate = ["eo_bridge.install.after_migrate"]

app_include_js = ["sidebar_animation.bundle.js"]
app_include_css = "sidebar_animation.bundle.css"

doctype_js = {
	"EO Bridge Settings": "public/js/eo_bridge_settings.js",
}

scheduler_events = {
	"cron": {
		# كل 5 دقايق: بيقرر لو المزامنة مستحقة (يومي/كل كام دقيقة) أو فيه محاولة فاشلة تعيد
		"*/5 * * * *": [
			"eo_bridge.stock_sync.push_stock_changes",
		],
	},
	"hourly": [
		"eo_bridge.tasks.retry_failed_events",
	],
	"daily": [
		"eo_bridge.tasks.purge_old_events",
		"eo_bridge.tasks.reconcile_open_orders",
		"eo_bridge.stock_sync.refresh_registry",
		"eo_bridge.stock_sync.purge_logs",
	],
}
