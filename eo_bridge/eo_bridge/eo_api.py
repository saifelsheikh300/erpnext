"""Read-only client for the EasyOrders public API.

The documented rate limit is 40 requests per minute per key, so callers must
never loop tightly over this client.
"""

import frappe
import requests

from eo_bridge.utils import api_base, get_settings

TIMEOUT = 20


class EOError(Exception):
	pass


def _headers():
	settings = get_settings()
	key = settings.get_password("eo_api_key", raise_exception=False) if settings.eo_api_key else None
	if not key:
		raise EOError("EO Bridge Settings: eo_api_key is not set")
	return {"Api-Key": key}


def _get(path, params=None):
	url = f"{api_base()}/{path.lstrip('/')}"
	try:
		response = requests.get(url, headers=_headers(), params=params or {}, timeout=TIMEOUT)
	except requests.RequestException as exc:
		raise EOError(f"EasyOrders request failed: {exc}") from exc

	if response.status_code == 200:
		try:
			return response.json()
		except ValueError as exc:
			raise EOError("EasyOrders returned invalid JSON") from exc

	raise EOError(f"EasyOrders HTTP {response.status_code}: {response.text[:300]}")


def get_order(order_id):
	return _get(f"orders/{order_id}")


def get_products(params=None):
	return _get("products", params=params)


def store_is_active():
	"""Returns (True, None) when the store answers, else (False, reason)."""
	try:
		get_products({"limit": 1})
		return True, None
	except EOError as exc:
		message = str(exc)
		if "Store not active" in message:
			return False, "store_not_active"
		return False, message
