"""Push stock quantities from ERPNext to EasyOrders.

Direction is one way: ERPNext -> EasyOrders. The store never decides stock, and
this job never writes stock into ERPNext.

Schedule comes from the settings:
  sync_mode = daily     -> once a day, at sync_hour (server time)
  sync_mode = interval  -> every sync_interval_minutes

The scheduler ticks every 5 minutes and decides whether a pass is due. When a
pass fails (network down, machine was off, 401, 429) the failed items are retried
every 5 minutes until they succeed, so the store catches up on its own.
"""

import time

import frappe
import requests
from frappe.utils import add_to_date, cint, flt, get_datetime, now_datetime

from eo_bridge.utils import api_base, get_settings

TIMEOUT = 20


def _as_datetime(value):
	"""Settings and DB values can arrive as strings; never subtract one from a datetime."""
	return get_datetime(value) if value else None
PAUSE_BETWEEN_CALLS = 2.0  # the API allows 40 requests per minute per key
RETRY_MINUTES = 5


def push_stock_changes(force=False):
	frappe.set_user("Administrator")
	settings = get_settings()
	if not settings.sync_enabled:
		return

	if not force and not (_schedule_due(settings) or _retry_due(settings)):
		return

	headers = _headers(settings)
	pending = _pending(settings)
	now = now_datetime()

	if not pending:
		# Nothing due. Record the attempt only: a run that pushed nothing must not
		# claim success and must not clear the error of items still waiting for
		# their retry window.
		_set(settings, "last_sync_at", now)
		return

	failed = False
	last_error = None
	for row, target in pending:
		ok, stop, error = _push_one(settings, row, target, headers)
		time.sleep(PAUSE_BETWEEN_CALLS)
		if not ok:
			failed = True
			last_error = error or last_error
		if stop:
			break

	_set(settings, "last_sync_at", now)

	if failed:
		_set(settings, "last_error", str(last_error or "")[:500])
	elif _failed_count() == 0:
		_set(settings, "last_success_at", now)
		_set(settings, "last_error", None)
	# else: every item pushed now succeeded, but other items are still failed and
	# waiting for their retry. Keep the last error visible so the screen does not
	# claim the problem is gone while it is not.


@frappe.whitelist()
def sync_now():
	"""Settings button: run a sync pass immediately, ignoring the schedule."""
	frappe.only_for(("System Manager", "Stock Manager"))
	frappe.enqueue(
		"eo_bridge.stock_sync.push_stock_changes",
		queue="long",
		timeout=1800,
		force=True,
		job_id="eo-stock-sync-manual",
		deduplicate=True,
	)
	return {"queued": True}


@frappe.whitelist()
def health():
	"""Status the settings form shows: is the schedule actually running?"""
	settings = get_settings()
	now = now_datetime()

	expected_minutes = 24 * 60 if (settings.sync_mode or "daily") == "daily" else (cint(settings.sync_interval_minutes) or 15)
	last = _as_datetime(settings.last_sync_at)
	age = int((now - last).total_seconds() // 60) if last else None

	return {
		"enabled": bool(settings.sync_enabled),
		"mode": settings.sync_mode or "daily",
		"last_sync_at": str(last) if last else None,
		"last_success_at": str(settings.last_success_at) if settings.last_success_at else None,
		"minutes_since_last_run": age,
		"stale": age is None or age > 2 * expected_minutes,
		"pending_retries": _failed_count(),
		"last_error": settings.last_error,
		"api_base": api_base(settings),
	}


def refresh_registry():
	"""Create/refresh sync rows for items that carry an EasyOrders code."""
	frappe.set_user("Administrator")
	meta = frappe.get_meta("Item")
	if not meta.has_field("custom_eo_sku"):
		return

	items = frappe.get_all(
		"Item",
		filters={"custom_eo_sku": ["is", "set"]},
		fields=["name", "custom_eo_sku", "custom_eo_product_taager_code", "custom_eo_variant_taager_code"],
		limit=5000,
	)
	for item in items:
		_sync_row(item)


def register_item(item_code):
	"""Called when an order matches an item, so new SKUs enter the sync list."""
	if not frappe.get_meta("Item").has_field("custom_eo_sku"):
		return
	row = frappe.db.get_value(
		"Item",
		item_code,
		["name", "custom_eo_sku", "custom_eo_product_taager_code", "custom_eo_variant_taager_code"],
		as_dict=True,
	)
	if row and row.custom_eo_sku:
		_sync_row(row)


def purge_logs():
	frappe.set_user("Administrator")
	settings = get_settings()
	days = cint(settings.retention_days) or 90
	cutoff = add_to_date(now_datetime(), days=-days)
	frappe.db.delete("EO Stock Sync Log", {"pushed_at": ["<", cutoff]})
	frappe.db.commit()


# --------------------------------------------------------------------------- #
# scheduling
# --------------------------------------------------------------------------- #
def _schedule_due(settings):
	mode = (settings.sync_mode or "daily").strip()

	if mode == "interval":
		minutes = cint(settings.sync_interval_minutes) or 15
		last = _as_datetime(settings.last_sync_at)
		if not last:
			return True
		return now_datetime() >= add_to_date(last, minutes=minutes)

	now = now_datetime()
	target = now.replace(hour=cint(settings.sync_hour), minute=0, second=0, microsecond=0)
	if now < target:
		return False
	last = _as_datetime(settings.last_sync_at)
	if not last:
		return True
	return last < target


def _retry_due(settings):
	return bool(
		frappe.get_all(
			"EO Stock Sync Item",
			filters={"enabled": 1, "last_status": "failed", "next_retry_at": ["<=", now_datetime()]},
			limit=1,
			pluck="name",
		)
	)


# --------------------------------------------------------------------------- #
# work
# --------------------------------------------------------------------------- #
def _headers(settings):
	key = settings.get_password("eo_api_key", raise_exception=False) if settings.eo_api_key else None
	if not key:
		raise frappe.ValidationError("EO Bridge Settings: eo_api_key is not set")
	return {"Api-Key": key, "Content-Type": "application/json"}


def _pending(settings):
	max_per_run = cint(settings.sync_max_per_run) or 30
	rows = frappe.get_all(
		"EO Stock Sync Item",
		filters={"enabled": 1},
		fields=[
			"name",
			"item_code",
			"eo_sku",
			"eo_product_taager_code",
			"eo_variant_taager_code",
			"last_pushed_qty",
			"last_status",
			"attempts",
			"next_retry_at",
		],
		limit=max_per_run * 5,
		order_by="modified asc",
	)

	retries, changes = [], []
	for row in rows:
		retry_at = _as_datetime(row.get("next_retry_at"))
		waiting = bool(retry_at and retry_at > now_datetime())
		if waiting:
			continue
		target = _target_qty(row.item_code, settings.warehouse)
		if target is None:
			continue
		if row.last_status == "failed":
			retries.append((row, int(target)))
		elif row.last_status == "success" and flt(row.last_pushed_qty) == flt(target):
			continue
		else:
			changes.append((row, int(target)))

	return (retries + changes)[:max_per_run]


def _target_qty(item_code, warehouse):
	if not warehouse:
		return None
	qty = frappe.db.get_value("Bin", {"item_code": item_code, "warehouse": warehouse}, "actual_qty")
	return int(flt(qty))


def _endpoint(row):
	if row.eo_variant_taager_code and row.eo_product_taager_code:
		return f"products/variants/{row.eo_product_taager_code}/{row.eo_variant_taager_code}/quantity"
	if row.eo_sku:
		return f"products/sku/{row.eo_sku}/quantity"
	return None


def _push_one(settings, row, target, headers):
	endpoint = _endpoint(row)
	if not endpoint:
		_log(row, target, "failed", None, "no EasyOrders code on the item")
		_after_failure(row, "no EasyOrders code on the item")
		return False, False, "no EasyOrders code on the item"

	url = f"{api_base(settings)}/{endpoint}"
	try:
		response = requests.patch(url, headers=headers, json={"quantity": max(0, target)}, timeout=TIMEOUT)
	except requests.RequestException as exc:
		_log(row, target, "failed", None, str(exc)[:500])
		_after_failure(row, str(exc))
		return False, False, str(exc)

	if response.status_code in (200, 201, 204):
		frappe.db.set_value(
			"EO Stock Sync Item",
			row.name,
			{
				"last_pushed_qty": target,
				"last_status": "success",
				"last_pushed_at": now_datetime(),
				"attempts": 0,
				"next_retry_at": None,
				"last_error": None,
			},
			update_modified=False,
		)
		_log(row, target, "success", response.status_code, response.text[:500])
		return True, False, None

	error = f"HTTP {response.status_code}: {response.text[:200]}"
	_log(row, target, "failed", response.status_code, response.text[:500])
	_after_failure(row, error)
	# 429 means the per-key rate limit: stop this pass, the 5 minute tick retries.
	return False, response.status_code == 429, error


def _after_failure(row, error):
	frappe.db.set_value(
		"EO Stock Sync Item",
		row.name,
		{
			"last_status": "failed",
			"attempts": cint(row.attempts) + 1,
			"last_error": str(error)[:500],
			"last_pushed_at": now_datetime(),
			"next_retry_at": add_to_date(now_datetime(), minutes=RETRY_MINUTES),
		},
		update_modified=False,
	)


def _log(row, target, status, http_status, response_text):
	doc = frappe.get_doc(
		{
			"doctype": "EO Stock Sync Log",
			"item_code": row.item_code,
			"sku": row.eo_sku or row.eo_variant_taager_code,
			"endpoint": _endpoint(row),
			"quantity": max(0, target),
			"previous_qty": int(flt(row.last_pushed_qty)),
			"status": status,
			"http_status": http_status,
			"response": (response_text or "")[:500],
			"pushed_at": now_datetime(),
		}
	)
	doc.flags.ignore_permissions = True
	doc.insert()
	frappe.db.commit()


def _failed_count():
	"""Items that failed and have not succeeded since."""
	return frappe.db.count("EO Stock Sync Item", {"last_status": "failed", "enabled": 1})


def _set(settings, field, value):
	frappe.db.set_single_value("EO Bridge Settings", field, value)
	frappe.db.commit()


def _sync_row(item):
	name = frappe.db.get_value("EO Stock Sync Item", {"item_code": item.name}, "name")
	values = {
		"eo_sku": item.custom_eo_sku,
		"eo_product_taager_code": item.get("custom_eo_product_taager_code"),
		"eo_variant_taager_code": item.get("custom_eo_variant_taager_code"),
	}
	if name:
		frappe.db.set_value("EO Stock Sync Item", name, values, update_modified=False)
		return name

	doc = frappe.get_doc({"doctype": "EO Stock Sync Item", "item_code": item.name, **values})
	doc.flags.ignore_permissions = True
	doc.insert()
	return doc.name
