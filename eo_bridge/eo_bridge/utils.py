import hashlib
import hmac
import json
import re

import frappe

EO_API_BASE = "https://api.easy-orders.net/api/v1/external-apps"
API_PATH = "/api/v1/external-apps"


def normalize_api_base(value):
	"""Resolve whatever the user typed into the full API root.

	Accepts a bare domain (api.easy-orders.net), a URL without the path, or the
	full base. The /api/v1/external-apps path is appended when it is missing, so a
	domain-only value can never silently break every call.
	"""
	value = (value or "").strip()
	if not value:
		return EO_API_BASE

	value = value.rstrip("/")
	if value.endswith(API_PATH):
		return value
	if not re.match(r"^https?://", value, re.I):
		value = "https://" + value
	return value + API_PATH


def api_base(settings=None):
	"""Official API base, unless EO Bridge Settings points at a mock/staging server."""
	settings = settings or get_settings()
	raw = settings.get("eo_api_base") if hasattr(settings, "get") else None
	return normalize_api_base(raw)

ORDER_STATUSES = [
	"pending",
	"confirmed",
	"pending_payment",
	"paid",
	"paid_failed",
	"processing",
	"waiting_for_pickup",
	"in_delivery",
	"delivered",
	"canceled",
	"returning_from_delivery",
	"request_refund",
	"refund_in_progress",
	"refunded",
]

# Transitions that may move an order forward or into an exception state.
# Anything not listed here is treated as an illegal transition and quarantined.
ALLOWED_TRANSITIONS = {
	"pending": {"confirmed", "pending_payment", "paid", "processing", "canceled"},
	"confirmed": {"pending_payment", "paid", "processing", "waiting_for_pickup", "in_delivery", "canceled"},
	"pending_payment": {"paid", "paid_failed", "confirmed", "canceled"},
	"paid": {"processing", "waiting_for_pickup", "in_delivery", "canceled", "request_refund", "refund_in_progress", "refunded"},
	"paid_failed": {"pending_payment", "paid", "canceled"},
	"processing": {"waiting_for_pickup", "in_delivery", "canceled", "returning_from_delivery"},
	"waiting_for_pickup": {"in_delivery", "canceled"},
	"in_delivery": {"delivered", "canceled", "returning_from_delivery"},
	"delivered": {"returning_from_delivery", "request_refund", "refund_in_progress", "refunded"},
	"canceled": set(),
	"returning_from_delivery": {"in_delivery", "delivered", "canceled", "request_refund", "refund_in_progress", "refunded"},
	"request_refund": {"refund_in_progress", "refunded", "canceled"},
	"refund_in_progress": {"refunded", "canceled"},
	"refunded": set(),
}

CLOSED_STATUSES = ("delivered", "canceled", "refunded")


def get_settings():
	return frappe.get_cached_doc("EO Bridge Settings")


def sha256(raw):
	if isinstance(raw, str):
		raw = raw.encode("utf-8")
	return hashlib.sha256(raw or b"").hexdigest()


def check_secret(given, expected):
	"""Constant-time comparison of the `secret` header against the stored secret."""
	if not given or not expected:
		return False
	try:
		return hmac.compare_digest(str(given), str(expected))
	except Exception:
		return False


def secret_for(event_type, settings):
	"""Each webhook type has its own secret. Never fall back from one to the other."""
	if event_type == "orders":
		return settings.get_password("secret_orders", raise_exception=False) if settings.secret_orders else None
	return settings.get_password("secret_status", raise_exception=False) if settings.secret_status else None


def detect_event_type(payload):
	if not isinstance(payload, dict):
		return None
	if payload.get("event_type") == "order-status-update":
		return "order-status-update"
	if payload.get("id") and ("cart_items" in payload or "total_cost" in payload):
		return "orders"
	return None


def order_id_for(event_type, payload):
	return payload.get("id") if event_type == "orders" else payload.get("order_id")


def event_base_key(event_type, payload):
	if event_type == "orders":
		return f"orders:{payload.get('id')}"
	# frappe.as_json() takes no sort_keys kwarg; it raised TypeError and killed every
	# status event at store time (500 store_failed). json.dumps is stable and safe.
	body = json.dumps(payload, indent=None, sort_keys=True, ensure_ascii=False, default=str)
	return "status:{0}:{1}->{2}:{3}".format(
		payload.get("order_id"),
		payload.get("old_status"),
		payload.get("new_status"),
		sha256(body)[:8],
	)


def is_allowed_transition(old_status, new_status):
	if not old_status:
		return True
	if old_status == new_status:
		return True
	if old_status not in ALLOWED_TRANSITIONS:
		return False
	return new_status in ALLOWED_TRANSITIONS[old_status]


def normalize_phone(raw):
	"""Egyptian mobile numbers are the customer identity. Returns a normalized form or None."""
	if not raw:
		return None
	digits = re.sub(r"\D", "", str(raw))
	if not digits:
		return None
	if digits.startswith("00"):
		digits = digits[2:]
	if digits.startswith("20") and len(digits) == 12:
		digits = "0" + digits[2:]
	if digits.startswith("1") and len(digits) == 10:
		digits = "0" + digits
	if not re.fullmatch(r"0\d{9,10}", digits):
		return None
	return digits


def as_float(value, default=0.0):
	try:
		return float(value)
	except (TypeError, ValueError):
		return default


def money_equal(a, b, tolerance=0.01):
	return abs(as_float(a) - as_float(b)) <= tolerance


def quarantine(event, reason, error=None):
	"""Mark an event as stored but not converted. Always returns a result dict."""
	if error:
		frappe.log_error(title=f"EO Bridge quarantine: {reason} ({event.name})", message=str(error))
	return {"state": "quarantined", "reason": reason}
