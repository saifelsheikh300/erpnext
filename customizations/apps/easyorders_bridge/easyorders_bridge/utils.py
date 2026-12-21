"""Shared helpers: settings, phone matching, logging and webhook signatures."""

import hashlib
import hmac
import time

import frappe
from frappe.utils import now_datetime

SETTINGS_DOCTYPE = "EasyOrders Settings"
LOG_DOCTYPE = "EasyOrders Log"
ORDER_MAP_DOCTYPE = "EasyOrders Order"
ITEM_MAP_DOCTYPE = "EasyOrders Item Map"

DEFAULT_BASE_URL = "https://api.easy-orders.net/api/partners-apps/v1"

# A webhook older than this is refused, so a request caught on the way cannot be
# replayed later. The same five minutes EasyOrders uses in its own examples.
WEBHOOK_MAX_AGE_SECONDS = 300

# How long an event id stays in the cache, so a retried delivery is dropped.
EVENT_CACHE_SECONDS = 7 * 24 * 60 * 60

MAX_LOGGED_BODY = 20000


class EasyOrdersError(frappe.ValidationError):
	"""A problem we can explain to the user in the settings or in the log."""


class EasyOrdersAuthError(EasyOrdersError):
	"""No token, or the token was refused."""


class EasyOrdersAPIError(EasyOrdersError):
	"""The API answered an error."""

	def __init__(self, message, status=None, code=None, retry_after=None, payload=None):
		super().__init__(message)
		self.status = status
		self.code = code
		self.retry_after = retry_after
		self.payload = payload


def get_settings():
	return frappe.get_cached_doc(SETTINGS_DOCTYPE)


def now_iso():
	return now_datetime().strftime("%Y-%m-%dT%H:%M:%SZ")


def normalize_phone(value):
	"""Digits only, keeping a country code when the number carries one."""
	if not value:
		return ""
	digits = "".join(char for char in str(value) if char.isdigit())
	if digits.startswith("00"):
		digits = digits[2:]
	return digits


def phone_tail(value, length=10):
	"""The last digits of a phone number, which is what a match is made on."""
	digits = normalize_phone(value)
	if not digits:
		return ""
	return digits[-length:] if len(digits) >= length else digits


def header_value(headers, name):
	"""Read a header whatever case the client sent it in."""
	if not headers:
		return ""
	for key in (name, name.lower(), name.upper()):
		try:
			value = headers.get(key)
		except AttributeError:
			value = None
		if value:
			return value
	return ""


def verify_webhook_signature(raw_body, headers, secret, now=None):
	"""HMAC-SHA256 of "<timestamp>.<raw body>", keyed with the app's client secret.

	`raw_body` must be the body exactly as received, before any JSON parsing.
	"""
	if not secret:
		return False
	timestamp = header_value(headers, "X-EO-Timestamp")
	signature = header_value(headers, "X-EO-Signature")
	if not timestamp or not signature or not timestamp.isdigit():
		return False
	now = time.time() if now is None else now
	if abs(now - int(timestamp)) > WEBHOOK_MAX_AGE_SECONDS:
		return False
	body = raw_body or b""
	if isinstance(body, str):
		body = body.encode("utf-8")
	expected = hmac.new(
		secret.encode("utf-8"), timestamp.encode("utf-8") + b"." + body, hashlib.sha256
	).hexdigest()
	return hmac.compare_digest(expected, signature.strip())


def event_already_seen(event_id):
	"""True when this event id was handled before. Otherwise remember it."""
	if not event_id:
		return False
	cache = frappe.cache()
	key = "easyorders:event:" + str(event_id)
	if cache.get(key):
		return True
	cache.set(key, 1, ex=EVENT_CACHE_SECONDS)
	return False


def truncate(value, limit=MAX_LOGGED_BODY):
	if value is None:
		return ""
	if isinstance(value, bytes):
		value = value.decode("utf-8", errors="replace")
	if not isinstance(value, str):
		try:
			value = frappe.as_json(value)
		except Exception:
			value = str(value)
	return value[:limit]


def log(
	direction,
	event_type="",
	message="",
	endpoint="",
	http_status=None,
	easyorders_order_id="",
	reference_doctype="",
	reference_name="",
	request_body=None,
	response_body=None,
	error="",
	idempotency_key="",
):
	"""Write one row of EasyOrders Log. Never raises: a log must not break the work."""
	try:
		doc = frappe.new_doc(LOG_DOCTYPE)
		doc.direction = direction
		doc.event_type = (event_type or "")[:140]
		doc.message = truncate(message, 1000)
		doc.endpoint = (endpoint or "")[:500]
		doc.http_status = http_status
		doc.easyorders_order_id = (easyorders_order_id or "")[:140]
		doc.reference_doctype = reference_doctype or ""
		doc.reference_name = reference_name or ""
		doc.request_body = truncate(request_body)
		doc.response_body = truncate(response_body)
		doc.error = truncate(error, 5000)
		doc.idempotency_key = (idempotency_key or "")[:255]
		doc.insert(ignore_permissions=True)
	except Exception:
		frappe.log_error(title="EasyOrders: could not write the log row")
