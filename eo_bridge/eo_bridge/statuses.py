"""Apply an EasyOrders `order-status-update` event.

ERPNext is the single source of truth for stock. This module therefore never
creates invoices, delivery notes or payments and never moves stock. It records
the EasyOrders status and flags the order for the human action that the status
implies, with a reason code the operator can act on.
"""

import frappe
from frappe.utils import now_datetime

from eo_bridge.utils import get_settings, is_allowed_transition, quarantine

# Status -> why a human needs to look at it. None means "record only".
REVIEW_REASON = {
	"paid": "invoice_pending",
	"delivered": "invoice_pending",
	"processing": "stock_action_pending",
	"waiting_for_pickup": "stock_action_pending",
	"in_delivery": "stock_action_pending",
	"canceled": "cancel_pending",
	"returning_from_delivery": "return_pending",
	"request_refund": "refund_review",
	"refund_in_progress": "refund_review",
	"refunded": "refund_review",
	"paid_failed": "payment_review",
	"pending": None,
	"confirmed": None,
	"pending_payment": None,
}


def handle_status_update(event, payload):
	get_settings()  # keep settings loaded for cache consistency

	eo_order_id = payload.get("order_id")
	new_status = payload.get("new_status")

	if not eo_order_id or not new_status:
		return quarantine(event, "missing_id")

	link_name = frappe.db.get_value("EO Order Link", {"eo_order_id": eo_order_id}, "name")
	if not link_name:
		# The order has not been recorded yet: pull it from EasyOrders, then let the
		# normal retry backoff bring this event back once the order exists.
		frappe.enqueue(
			"eo_bridge.tasks.fetch_and_ingest_order",
			queue="long",
			timeout=600,
			eo_order_id=eo_order_id,
			job_id=f"eo-fetch-{eo_order_id}",
			deduplicate=True,
		)
		raise frappe.ValidationError("order_not_found_local")

	link = frappe.get_doc("EO Order Link", link_name)

	if new_status == link.status:
		return {"state": "duplicate", "linked_doctype": "EO Order Link", "linked_name": link.name}

	if not is_allowed_transition(link.status, new_status):
		return quarantine(event, "illegal_transition")

	_apply_status(link, new_status)

	reason = REVIEW_REASON.get(new_status)
	if reason:
		_flag(link, reason)

	return {"state": "processed", "linked_doctype": "EO Order Link", "linked_name": link.name}


def _apply_status(link, status):
	link.db_set("status", status)
	link.db_set("last_event_at", now_datetime())
	link.db_set("last_synced_at", now_datetime())

	if link.sales_order:
		meta = frappe.get_meta("Sales Order")
		if meta.has_field("custom_eo_status"):
			frappe.db.set_value(
				"Sales Order", link.sales_order, "custom_eo_status", status, update_modified=False
			)


def _flag(link, reason):
	link.db_set("needs_review", 1)
	link.db_set("review_reason", reason)
