"""HTTP client for the EasyOrders Admin API (v1).

Every request carries `Authorization: Bearer <store access token>`. The token
lasts one hour and is renewed with the refresh token; a refresh token works
once, so refreshes are serialised with a file lock (EasyOrders revokes the
whole installation when a spent refresh token is used twice).

Docs: https://developers-docs.easyorders.ai/concepts/requests.md
"""

import json
import time

import requests
from frappe.utils import add_to_date, cint, get_datetime, now_datetime
from frappe.utils.synchronization import file_lock

from easyorders_bridge.utils import (
	DEFAULT_BASE_URL,
	EasyOrdersAPIError,
	EasyOrdersAuthError,
	EasyOrdersError,
	get_settings,
	log,
)

TOKEN_ENDPOINT = "https://api.easy-orders.net/oauth/token"
REQUEST_TIMEOUT = 30
TOKEN_REFRESH_LOCK = "easyorders-token-refresh"


def base_url(settings=None):
	settings = settings or get_settings()
	return (settings.base_url or DEFAULT_BASE_URL).rstrip("/")


def token_is_expiring(settings, margin_minutes=5):
	if not settings.token_expires_at:
		return False
	return get_datetime(settings.token_expires_at) <= add_to_date(now_datetime(), minutes=margin_minutes)


def get_access_token(settings=None):
	settings = settings or get_settings()
	if not settings.client_id:
		raise EasyOrdersAuthError("حط client id و client secret في إعدادات EasyOrders الأول.")
	if not settings.get_password("access_token", raise_exception=False):
		raise EasyOrdersAuthError(
			"مفيش access token. اضغط «اربط EasyOrders» في الإعدادات، أو الصق التوكن يدويًا."
		)
	if token_is_expiring(settings):
		refresh_access_token(settings)
		settings.reload()
	return settings.get_password("access_token", raise_exception=False)


def _save_tokens(payload, settings=None):
	"""Store a token answer on the settings single doc."""
	settings = settings or get_settings()
	doc = get_settings()
	doc.access_token = payload.get("access_token")
	doc.refresh_token = payload.get("refresh_token")
	expires_in = cint(payload.get("expires_in")) or 3600
	doc.token_expires_at = add_to_date(now_datetime(), seconds=expires_in)
	if payload.get("store_id"):
		doc.store_id = payload.get("store_id")
	if payload.get("scope"):
		doc.granted_scope = payload.get("scope")
	doc.flags.ignore_permissions = True
	doc.flags.ignore_version = True
	doc.save()
	return doc


def refresh_access_token(settings=None, force=False):
	"""Renew the access token, once at a time, and store the new pair."""
	settings = settings or get_settings()
	with file_lock(lock_name=TOKEN_REFRESH_LOCK, timeout=120):
		settings.reload()
		if not force and not token_is_expiring(settings):
			return
		refresh_token = settings.get_password("refresh_token", raise_exception=False)
		if not refresh_token:
			raise EasyOrdersAuthError("مفيش refresh token، فالازم تعيد الربط من الإعدادات.")
		payload = {
			"grant_type": "refresh_token",
			"client_id": settings.client_id,
			"client_secret": settings.get_password("client_secret", raise_exception=False),
			"refresh_token": refresh_token,
		}
		try:
			response = requests.post(TOKEN_ENDPOINT, json=payload, timeout=REQUEST_TIMEOUT)
		except requests.RequestException as exc:
			log("Outbound", "oauth_refresh", endpoint=TOKEN_ENDPOINT, error=str(exc))
			raise EasyOrdersError("مش قادر أوصل لـ EasyOrders: {}".format(exc))
		data = _json_or_raw(response)
		log(
			"Outbound",
			"oauth_refresh",
			endpoint=TOKEN_ENDPOINT,
			http_status=response.status_code,
			response_body=data,
			error="" if response.ok else str(data),
		)
		if not response.ok:
			raise EasyOrdersAuthError(
				"EasyOrders رفض تجديد التوكن ({}). غالبًا محتاج تعيد الربط.".format(
					(data.get("error") or "http_{}".format(response.status_code))
				)
			)
		_save_tokens(data, settings)


def _json_or_raw(response):
	try:
		return response.json()
	except ValueError:
		return {"raw": (response.text or "")[:2000]}


def request(method, path, params=None, json_body=None, idempotency_key=None, settings=None, retry_on_401=True):
	"""One API call, logged, with a single retry after a token refresh."""
	settings = settings or get_settings()
	url = base_url(settings) + path
	headers = {
		"Authorization": "Bearer " + get_access_token(settings),
		"Accept": "application/json",
	}
	if json_body is not None:
		headers["Content-Type"] = "application/json"
	if idempotency_key:
		headers["Idempotency-Key"] = idempotency_key

	try:
		response = requests.request(
			method,
			url,
			params=params,
			data=json.dumps(json_body) if json_body is not None else None,
			headers=headers,
			timeout=REQUEST_TIMEOUT,
		)
	except requests.RequestException as exc:
		log(
			"Outbound",
			path,
			endpoint=url,
			request_body=json_body,
			idempotency_key=idempotency_key,
			error=str(exc),
		)
		raise EasyOrdersError("مش قادر أوصل لـ EasyOrders: {}".format(exc))

	payload = _json_or_raw(response)
	log(
		"Outbound",
		path,
		endpoint=url,
		http_status=response.status_code,
		request_body=json_body,
		response_body=payload,
		idempotency_key=idempotency_key,
		error="" if response.ok else str((payload.get("error") or {}).get("message") or ""),
	)

	if response.status_code == 401 and retry_on_401:
		refresh_access_token(settings, force=True)
		return request(
			method,
			path,
			params=params,
			json_body=json_body,
			idempotency_key=idempotency_key,
			settings=settings,
			retry_on_401=False,
		)

	if response.status_code >= 400:
		error = payload.get("error") or {}
		code = error.get("code") or "http_{}".format(response.status_code)
		message = error.get("message") or (response.text or "")[:300]
		retry_after = response.headers.get("Retry-After")
		raise EasyOrdersAPIError(
			"EasyOrders: {} ({})".format(message, code),
			status=response.status_code,
			code=code,
			retry_after=cint(retry_after) or None,
			payload=payload,
		)

	return payload


# Orders
# ------

def get_order(order_id):
	return request("GET", "/orders/{}".format(order_id)).get("order") or {}


def add_order_note(order_id, note, note_type="private", idempotency_key=None):
	return request(
		"POST",
		"/orders/{}/notes".format(order_id),
		json_body={"note": note, "type": note_type},
		idempotency_key=idempotency_key,
	)


def set_order_status(order_id, status):
	return request("POST", "/orders/{}/status".format(order_id), json_body={"status": status})


def set_payment_status(order_id, status):
	return request("POST", "/orders/{}/payment-status".format(order_id), json_body={"payment_status": status})


# Products and stock
# ------------------

def get_product(product_id, join="variants"):
	params = {"join": join} if join else None
	return request("GET", "/products/{}".format(product_id), params=params).get("product") or {}


def find_product_by_sku(sku):
	"""The store's product whose SKU is exactly this code, or None."""
	payload = request(
		"GET",
		"/products",
		params={"limit": 1, "filter": "sku||$eq||{}".format(sku)},
	)
	rows = payload.get("data") or []
	return rows[0] if rows else None


def adjust_stock(product_id, delta, variant_id=None, idempotency_key=None):
	body = {"delta": delta}
	if variant_id:
		body["variant_id"] = variant_id
	return request(
		"POST",
		"/products/{}/inventory/adjust".format(product_id),
		json_body=body,
		idempotency_key=idempotency_key,
	).get("inventory") or {}
