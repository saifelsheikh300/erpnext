app_name = "accounting_extras"
app_title = "Accounting Extras"
app_publisher = "Saif"
app_description = "Cheques lifecycle and profit distribution on top of ERPNext"
app_email = "saif@example.com"
app_license = "mit"

# Required apps
# ------------------
required_apps = ["frappe/erpnext"]

# Document Events
# ---------------
# A Payment Entry this app posted must not be cancelled from under the cheque:
# the cheque would keep a link to a cancelled entry and the books would lose the
# collection without anybody noticing. Mark the cheque returned instead.
doc_events = {
	"Payment Entry": {
		"on_cancel": "accounting_extras.cheques.protect.on_payment_entry_cancel",
	},
}

# Poll every five minutes so the UI's configured wall-clock time is honored
# to within one scheduler interval, rather than rounding to the hour.
scheduler_events = {
	"cron": {
		"*/5 * * * *": ["accounting_extras.backup.check_and_enqueue"],
	},
}

after_migrate = ["accounting_extras.backup.ensure_backup_settings"]
