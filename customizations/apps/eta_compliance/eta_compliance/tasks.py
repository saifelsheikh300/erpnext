"""Scheduled work: follow up on documents ETA has not finished validating."""

import frappe

from eta_compliance import utils
from eta_compliance.api import check_status


def poll_pending():
	"""Every 30 minutes: refresh the invoices still sitting in "Submitted"."""
	settings = utils.get_settings()
	if not settings.enabled:
		return

	batch = settings.poll_batch_size or 50
	for doctype in utils.INVOICE_DOCTYPES:
		pending = frappe.get_all(
			doctype,
			filters={"docstatus": 1, "eta_status": "Submitted", "eta_uuid": ("is", "set")},
			pluck="name",
			limit=batch,
		)
		for name in pending:
			try:
				check_status(doctype, name)
			except Exception:  # noqa: BLE001 - one bad document must not stop the batch
				frappe.log_error(title=f"ETA status poll failed for {name}")
