"""Background processing for stored webhook events."""

import json

import frappe
from frappe.utils import add_to_date, now_datetime

from eo_bridge.utils import CLOSED_STATUSES, get_settings


def process_event(event_name):
	frappe.set_user("Administrator")
	event = frappe.get_doc("EO Webhook Event", event_name)
	if event.state in ("processed", "duplicate", "quarantined"):
		return

	event.db_set("state", "processing")
	frappe.db.commit()

	try:
		payload = json.loads(event.payload)
		if event.event_type == "orders":
			from eo_bridge.orders import handle_order_created

			result = handle_order_created(event, payload)
		else:
			from eo_bridge.statuses import handle_status_update

			result = handle_status_update(event, payload)
	except Exception:
		frappe.db.rollback()
		_mark_failed(event, frappe.get_traceback())
		return

	frappe.db.commit()
	event.reload()
	event.db_set("state", result.get("state") or "processed")
	event.db_set("quarantine_reason", result.get("reason"))
	event.db_set("linked_doctype", result.get("linked_doctype"))
	event.db_set("linked_name", result.get("linked_name"))
	event.db_set("processed_at", now_datetime())
	frappe.db.commit()


def _mark_failed(event, traceback_text):
	settings = get_settings()
	event.reload()
	attempts = (event.attempts or 0) + 1
	max_retries = settings.max_retries or 5

	event.db_set("attempts", attempts)
	event.db_set("error", (traceback_text or "")[-2000:])
	event.db_set("processed_at", now_datetime())

	if attempts >= max_retries:
		event.db_set("state", "quarantined")
		event.db_set("quarantine_reason", "retry_exhausted")
	else:
		delay = [1, 5, 15, 60, 240][min(attempts - 1, 4)]
		event.db_set("state", "failed")
		event.db_set("next_retry_at", add_to_date(now_datetime(), minutes=delay))

	frappe.db.commit()
	frappe.log_error(title=f"EO Bridge: event failed ({event.name})", message=traceback_text)


def retry_failed_events():
	frappe.set_user("Administrator")
	rows = frappe.get_all(
		"EO Webhook Event",
		filters={"state": "failed", "next_retry_at": ["<=", now_datetime()]},
		pluck="name",
		limit=50,
		order_by="next_retry_at asc",
	)
	for name in rows:
		frappe.enqueue(
			"eo_bridge.tasks.process_event",
			queue="long",
			timeout=600,
			event_name=name,
			job_id=f"eo-event-{name}",
			deduplicate=True,
		)


def fetch_and_ingest_order(eo_order_id):
	frappe.set_user("Administrator")
	"""A status event arrived before the order was recorded: pull it from EasyOrders."""
	if frappe.db.exists("EO Order Link", {"eo_order_id": eo_order_id}):
		return

	from eo_bridge.eo_api import EOError, get_order
	from eo_bridge.orders import handle_order_created

	try:
		payload = get_order(eo_order_id)
	except EOError as exc:
		frappe.log_error(title=f"EO Bridge: could not fetch order {eo_order_id}", message=str(exc))
		raise

	key = f"orders:{eo_order_id}:fetched"
	if frappe.db.exists("EO Webhook Event", {"event_key": key}):
		event = frappe.get_doc("EO Webhook Event", {"event_key": key})
	else:
		event = frappe.get_doc(
			{
				"doctype": "EO Webhook Event",
				"event_key": key,
				"event_type": "orders",
				"eo_order_id": eo_order_id,
				"store_id": payload.get("store_id"),
				"state": "processing",
				"secret_ok": 1,
				"payload": frappe.as_json(payload),
				"received_at": now_datetime(),
			}
		)
		event.flags.ignore_permissions = True
		event.insert()
		frappe.db.commit()

	result = handle_order_created(event, payload)
	frappe.db.commit()
	event.reload()
	event.db_set("state", result.get("state") or "processed")
	event.db_set("quarantine_reason", result.get("reason"))
	event.db_set("linked_doctype", result.get("linked_doctype"))
	event.db_set("linked_name", result.get("linked_name"))
	event.db_set("processed_at", now_datetime())
	frappe.db.commit()


def reconcile_open_orders():
	frappe.set_user("Administrator")
	"""EasyOrders sends no events for order edits, so open orders are re-read by id."""
	settings = get_settings()
	if not settings.reconcile_enabled or not settings.eo_api_key:
		return

	open_statuses = [s for s in _open_statuses()]
	rows = frappe.get_all(
		"EO Order Link",
		filters={"status": ["in", open_statuses]},
		fields=["eo_order_id"],
		limit=20,
		order_by="last_synced_at asc",
	)
	for row in rows:
		frappe.enqueue(
			"eo_bridge.tasks.refresh_order_from_eo",
			queue="long",
			timeout=600,
			eo_order_id=row.eo_order_id,
			job_id=f"eo-refresh-{row.eo_order_id}",
			deduplicate=True,
		)


def _open_statuses():
	from eo_bridge.utils import ORDER_STATUSES

	return [s for s in ORDER_STATUSES if s not in CLOSED_STATUSES]


def refresh_order_from_eo(eo_order_id):
	frappe.set_user("Administrator")
	from eo_bridge.eo_api import EOError, get_order

	link = frappe.db.get_value("EO Order Link", {"eo_order_id": eo_order_id}, "name")
	if not link:
		return
	try:
		payload = get_order(eo_order_id)
	except EOError as exc:
		frappe.log_error(title=f"EO Bridge: reconcile failed for {eo_order_id}", message=str(exc))
		return

	link_doc = frappe.get_doc("EO Order Link", link)
	link_doc.db_set("last_synced_at", now_datetime())

	remote_status = payload.get("status")
	if remote_status and remote_status != link_doc.status:
		link_doc.db_set("needs_review", 1)
		link_doc.db_set("review_reason", f"remote_status_drift:{remote_status}")


def purge_old_events():
	frappe.set_user("Administrator")
	settings = get_settings()
	retention_days = settings.retention_days or 90
	cutoff = add_to_date(now_datetime(), days=-retention_days)

	rows = frappe.get_all(
		"EO Webhook Event",
		filters={"received_at": ["<", cutoff], "payload": ["is", "set"]},
		pluck="name",
		limit=500,
	)
	for name in rows:
		frappe.db.set_value("EO Webhook Event", name, "payload", None, update_modified=False)
	frappe.db.commit()
