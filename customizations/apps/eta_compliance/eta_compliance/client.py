"""HTTP client for the ETA e-invoicing API.

Endpoints and payloads follow the ETA SDK pages:
  POST /connect/token                                  login as taxpayer system
  POST /api/v1.0/documentsubmissions/                  submit signed documents
  GET  /api/v1.0/documents/{uuid}/details              status + validation result
  GET  /api/v1.0/documents/{uuid}/raw                  the document as ETA stores it
  PUT  /api/v1.0/documents/state/{uuid}/state          cancel (status=cancelled)

The identity service and the API live on different hosts, which is why
``identity_url`` and ``api_url`` are separate settings.
"""

import time

import requests

SANDBOX = {
	"identity_url": "https://id.preprod.eta.gov.eg/connect/token",
	"api_url": "https://api.preprod.invoicing.eta.gov.eg",
}
PRODUCTION = {
	"identity_url": "https://id.eta.gov.eg/connect/token",
	"api_url": "https://api.invoicing.eta.gov.eg",
}

RETRY_STATUS = {408, 429, 500, 502, 503, 504}


class ETAError(Exception):
	"""An error we can show the user as-is."""

	def __init__(self, message, status=None, payload=None):
		super().__init__(message)
		self.status = status
		self.payload = payload


class ETAClient:
	def __init__(self, settings, session=None, sleep=time.sleep):
		self.settings = settings
		self.session = session or requests.Session()
		self._sleep = sleep
		self._token = None
		self._token_expires_at = 0

	# -- auth -------------------------------------------------------------
	@property
	def identity_url(self):
		return self.settings.identity_url or SANDBOX["identity_url"]

	@property
	def api_url(self):
		return (self.settings.api_url or SANDBOX["api_url"]).rstrip("/")

	def _basic_auth(self):
		return (self.settings.client_id or "", self.settings.get_password("client_secret", raise_exception=False) or "")

	def access_token(self, force=False):
		"""client_credentials token, reused until a minute before it expires."""
		if not force and self._token and time.time() < self._token_expires_at - 60:
			return self._token

		response = self.session.post(
			self.identity_url,
			data={"grant_type": "client_credentials"},
			auth=self._basic_auth(),
			headers={"Content-Type": "application/x-www-form-urlencoded"},
			timeout=self.settings.request_timeout or 30,
		)
		if response.status_code != 200:
			raise ETAError(
				f"تسجيل الدخول لـ ETA فشل ({response.status_code}): {_short(response)}",
				status=response.status_code,
			)
		payload = response.json()
		self._token = payload.get("access_token")
		self._token_expires_at = time.time() + int(payload.get("expires_in") or 3600)
		if not self._token:
			raise ETAError("ETA رجّعت رد بدون access_token.")
		return self._token

	# -- transport --------------------------------------------------------
	def request(self, method, path, json=None, params=None, retries=None):
		"""One API call, retried on throttling and server errors."""
		attempts = (self.settings.max_retries or 3) if retries is None else retries
		url = f"{self.api_url}{path}"
		last_error = None

		for attempt in range(attempts + 1):
			try:
				response = self.session.request(
					method,
					url,
					json=json,
					params=params,
					headers={"Authorization": f"Bearer {self.access_token(force=attempt > 0)}", "Accept": "application/json"},
					timeout=self.settings.request_timeout or 30,
				)
			except requests.RequestException as error:
				last_error = ETAError(f"مش قادر أوصل لـ ETA: {error}")
			else:
				if response.status_code < 400:
					return _body(response)
				if response.status_code == 401 and attempt == 0:
					self.access_token(force=True)
					continue
				if response.status_code in RETRY_STATUS and attempt < attempts:
					self._sleep(_retry_after(response, attempt))
					continue
				last_error = ETAError(
					f"ETA رجّعت خطأ ({response.status_code}): {_short(response)}",
					status=response.status_code,
					payload=_body(response),
				)
				break

			if attempt < attempts:
				self._sleep(2**attempt)

		raise last_error or ETAError("الطلب لـ ETA فشل.")

	# -- API calls --------------------------------------------------------
	def submit(self, documents):
		"""POST a submission. Returns ETA's 202 body (accepted/rejected lists)."""
		return self.request("POST", "/api/v1.0/documentsubmissions/", json={"documents": documents})

	def document_details(self, uuid):
		return self.request("GET", f"/api/v1.0/documents/{uuid}/details")

	def document_raw(self, uuid):
		return self.request("GET", f"/api/v1.0/documents/{uuid}/raw")

	def cancel(self, uuid, reason):
		return self.request("PUT", f"/api/v1.0/documents/state/{uuid}/state", json={"status": "cancelled", "reason": reason})

	def search(self, params):
		return self.request("GET", "/api/v1.0/documents/search", params=params)


def _body(response):
	try:
		return response.json()
	except ValueError:
		return {"raw": response.text[:2000]}


def _retry_after(response, attempt):
	try:
		return float(response.headers.get("Retry-After", ""))
	except (TypeError, ValueError):
		return 2**attempt


def _short(response):
	body = _body(response)
	if isinstance(body, dict):
		message = body.get("message") or body.get("error_description") or body.get("error")
		if message:
			return str(message)[:400]
	return (response.text or "")[:400]
