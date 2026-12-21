"""Public endpoints: the EasyOrders webhook, the OAuth return, and manual actions.

The webhook is the only guest endpoint. It checks the HMAC signature over the
raw body, drops an event id it has seen, answers 2xx inside the ten seconds
EasyOrders waits, and does the work in a background job.
Docs: https://developers-docs.easyorders.ai/developer-api/webhooks.md
"""

import json
from urllib.parse import quote

import frappe

from easyorders_bridge import client, oauth, sync
from easyorders_bridge.utils import (
	EasyOrdersError,
	event_already_seen,
	get_settings,
	header_value,
	log,
	verify_webhook_signature,
)

WEBHOOK_PATH = "/api/method/easyorders_bridge.api.webhook"


@frappe.whitelist(allow_guest=True, methods=["POST"])
def webhook():
	settings = get_settings()
	if not settings.enabled:
		return {"ok": True, "skipped": "disabled"}

	raw = frappe.request.get_data() or b""
	secret = settings.get_password("webhook_secret", raise_exception=False) or settings.get_password(
		"client_secret", raise_exception=False
	)
	if not verify_webhook_signature(raw, frappe.request.headers, secret):
		log(
			"Inbound",
			"webhook_rejected",
			message="التوقيع مش مطابق، فالطلب اترفض.",
			http_status=401,
		)
		frappe.local.response["http_status_code"] = 401
		return {"ok": False, "error": "invalid_signature"}

	try:
		payload = json.loads(raw.decode("utf-8") or "{}")
	except ValueError:
		frappe.local.response["http_status_code"] = 400
		return {"ok": False, "error": "invalid_json"}

	topic = payload.get("topic") or header_value(frappe.request.headers, "X-EO-Topic")
	event_id = payload.get("event_id") or header_value(frappe.request.headers, "X-EO-Event-Id")
	resource_id = payload.get("resource_id")

	log(
		"Inbound",
		topic or "event",
		message="event {} — {}".format(event_id or "-", resource_id or "-"),
		http_status=200,
		easyorders_order_id=resource_id or "",
		request_body=payload,
	)

	if event_already_seen(event_id):
		return {"ok": True, "skipped": "duplicate"}

	frappe.enqueue(
		"easyorders_bridge.api.process_event",
		queue="short",
		timeout=900,
		event_id=event_id,
		topic=topic,
		resource_id=resource_id,
	)
	return {"ok": True}


def process_event(event_id=None, topic=None, resource_id=None):
	"""Background worker for one webhook event."""
	try:
		if topic and topic.startswith("orders/") and resource_id:
			sync.handle_order(resource_id, topic=topic)
		elif topic == "app/uninstalled":
			log("Inbound", topic, message="التطبيق اتشال من المتجر — وقف الإعدادات لو مش عايزه يشتغل.")
		else:
			log("Inbound", topic or "event", message="حدث مش متعامل معاه: {}".format(topic))
	except Exception as exc:
		frappe.db.rollback()
		log(
			"Inbound",
			topic or "event",
			easyorders_order_id=resource_id or "",
			message="معالجة الحدث {} فشلت.".format(event_id or "-"),
			error=str(exc),
		)
		frappe.log_error(title="EasyOrders: event {} failed".format(event_id or "-"))
	finally:
		frappe.db.commit()


# Manual actions from the settings page
# -------------------------------------

@frappe.whitelist()
def start_oauth():
	frappe.only_for("System Manager")
	frappe.local.response["type"] = "redirect"
	frappe.local.response["location"] = oauth.authorize_url()


@frappe.whitelist(allow_guest=True)
def oauth_callback(code=None, state=None, error=None, error_description=None):
	"""Where EasyOrders sends the merchant back after approving the app."""
	try:
		oauth.finish(code=code, state=state, error=error, error_description=error_description)
	except EasyOrdersError as exc:
		frappe.local.response["type"] = "redirect"
		frappe.local.response["location"] = "/app/easyorders-settings?easyorders_error={}".format(
			quote(str(exc)[:300])
		)
		return
	frappe.local.response["type"] = "redirect"
	frappe.local.response["location"] = "/app/easyorders-settings?easyorders_connected=1"


@frappe.whitelist()
def test_connection():
	frappe.only_for("System Manager")
	payload = client.request("GET", "/orders", params={"limit": 1})
	return {"ok": True, "orders_seen": len(payload.get("data") or [])}


@frappe.whitelist()
def sync_order(easyorders_order_id):
	frappe.only_for("System Manager")
	document = sync.handle_order(easyorders_order_id, force=True)
	return {"ok": True, "document": document}


@frappe.whitelist()
def push_stock_now(item_code=None):
	frappe.only_for("System Manager")
	from easyorders_bridge import stock

	if item_code:
		return {"ok": True, "quantity": stock.push_item_stock(item_code, force=True)}
	from easyorders_bridge import tasks

	return {"ok": True, "pushed": tasks.push_dirty_stock()}

@frappe.whitelist()
def check_install():
	"""What the install script prints, to show the app really landed on the site."""
	frappe.only_for("System Manager")
	return {
		"installed_apps": frappe.get_installed_apps(),
		"doctypes": frappe.get_all(
			"DocType", filters={"module": "EasyOrders Bridge"}, pluck="name", order_by="name"
		),
	}

@frappe.whitelist()
def google_drive_redirect_uri():
	"""The exact redirect URI this site sends to Google, read from frappe itself.

	frappe's GoogleOAuth builds it as get_url(full_address=True) + CALLBACK_METHOD.
	That path has moved between frappe versions (it used to be the drive
	authorize_access method directly), so it is read at runtime, never typed in.
	"""
	frappe.only_for("System Manager")
	drive_method = "/api/method/frappe.integrations.doctype.google_drive.google_drive.authorize_access"
	callback_method = None
	try:
		from frappe.integrations.google_oauth import CALLBACK_METHOD

		callback_method = CALLBACK_METHOD
	except Exception:
		callback_method = None
	return {
		"site_url": frappe.utils.get_url(),
		"redirect_uri": _redirect_base() + (callback_method or drive_method),
		"callback_method": callback_method or drive_method,
	}


def _redirect_base():
    url = frappe.utils.get_url(full_address=True)
    host = url.split("://", 1)[-1].split("/")[0]
    if host.startswith(("localhost", "127.0.0.1")):
        return url
    host = __import__("re").sub(r":[0-9]+$", "", host)
    parts = url.split("://", 1)[-1].split("/", 1)
    tail = "/" + parts[1] if len(parts) > 1 else ""
    return "https://" + host + tail
