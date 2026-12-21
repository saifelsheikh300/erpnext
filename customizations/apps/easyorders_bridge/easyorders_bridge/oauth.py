"""OAuth 2.0 authorization code flow with PKCE.

EasyOrders requires PKCE (S256) on the consent redirect and client credentials
on the token exchange. The docs show the consent page on "DASHBOARD-HOST"
without naming the host, so the host is a settings field you paste from the
developer portal instead of a value we guess.

Docs: https://developers-docs.easyorders.ai/authentication.md
"""

import base64
import hashlib
import secrets

import requests
from frappe.utils import add_to_date, now_datetime

from easyorders_bridge.client import TOKEN_ENDPOINT, _json_or_raw, _save_tokens
from easyorders_bridge.utils import EasyOrdersError, get_settings, log

STATE_CACHE_PREFIX = "easyorders:oauth_state:"
STATE_TTL_SECONDS = 600

# The scopes the bridge needs: read orders and customers, change orders, and
# read/write products for the stock push.
DEFAULT_SCOPE = "read_orders write_orders read_customers read_products write_products"


def pkce_pair():
	verifier = base64.urlsafe_b64encode(secrets.token_bytes(32)).rstrip(b"=").decode("ascii")
	challenge = (
		base64.urlsafe_b64encode(hashlib.sha256(verifier.encode("ascii")).digest())
		.rstrip(b"=")
		.decode("ascii")
	)
	return verifier, challenge


def authorize_url(settings=None, scope=DEFAULT_SCOPE):
	"""Build the consent URL and keep the PKCE verifier for the callback."""
	import frappe

	settings = settings or get_settings()
	if not settings.client_id:
		raise EasyOrdersError("حط client id الأول في إعدادات EasyOrders.")
	if not settings.authorize_base_url:
		raise EasyOrdersError(
			"حط عنوان صفحة الموافقة (authorize URL) في الإعدادات. "
			"دوكس EasyOrders بتكتبه DASHBOARD-HOST وما بتقولش الدومين، "
			"فخده من بوابة المطورين عندك والصقه في الخانة."
		)
	redirect_uri = settings.redirect_uri or "/api/method/easyorders_bridge.api.oauth_callback"
	verifier, challenge = pkce_pair()
	state = secrets.token_urlsafe(16)
	frappe.cache().set(STATE_CACHE_PREFIX + state, verifier, ex=STATE_TTL_SECONDS)
	params = {
		"response_type": "code",
		"client_id": settings.client_id,
		"redirect_uri": redirect_uri,
		"scope": scope,
		"state": state,
		"code_challenge": challenge,
		"code_challenge_method": "S256",
	}
	base = settings.authorize_base_url.rstrip("/")
	if not base.endswith("/oauth/authorize"):
		base = base + "/oauth/authorize"
	return base + "?" + "&".join("{}={}".format(key, requests.utils.quote(str(value), safe="")) for key, value in params.items())


def finish(code=None, state=None, error=None, error_description=None, settings=None):
	"""Exchange the code for a token pair and store it on the settings."""
	import frappe

	settings = settings or get_settings()
	if error:
		raise EasyOrdersError("EasyOrders رفض الموافقة: {} {}".format(error, error_description or ""))
	if not code or not state:
		raise EasyOrdersError("رجوع OAuth ناقص: مفيش code أو state.")
	cache = frappe.cache()
	verifier = cache.get(STATE_CACHE_PREFIX + state)
	if not verifier:
		raise EasyOrdersError("الـ state مش معروف أو انتهت صلاحيته. ابدأ الربط من الأول.")
	cache.delete(STATE_CACHE_PREFIX + state)

	payload = {
		"grant_type": "authorization_code",
		"client_id": settings.client_id,
		"client_secret": settings.get_password("client_secret", raise_exception=False),
		"code": code,
		"code_verifier": verifier,
		"redirect_uri": settings.redirect_uri or "/api/method/easyorders_bridge.api.oauth_callback",
	}
	response = requests.post(TOKEN_ENDPOINT, json=payload, timeout=30)
	data = _json_or_raw(response)
	log(
		"Outbound",
		"oauth_token",
		endpoint=TOKEN_ENDPOINT,
		http_status=response.status_code,
		response_body={key: value for key, value in data.items() if key != "access_token"},
		error="" if response.ok else str(data),
	)
	if not response.ok:
		raise EasyOrdersError(
			"EasyOrders رفض الكود: {}".format(data.get("error") or data.get("error_description") or response.status_code)
		)
	_save_tokens(data, settings)
	return data
