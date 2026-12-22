"""Shared helpers: settings, credentials, logging, invoice fields."""

from datetime import datetime
from zoneinfo import ZoneInfo

import frappe
from frappe.utils import get_datetime, now_datetime

from eta_compliance.builder import BuildConfig
from eta_compliance.signing import Credentials, SigningError, load_credentials

SETTINGS_DOCTYPE = "ETA Settings"
LOG_DOCTYPE = "ETA Submission Log"
INVOICE_DOCTYPES = ("Sales Invoice", "POS Invoice")


def get_settings():
	return frappe.get_cached_doc(SETTINGS_DOCTYPE)


def is_enabled() -> bool:
	settings = get_settings()
	return bool(settings.enabled and settings.client_id and settings.company)


def site_offset_minutes(posting_date=None) -> int:
	"""UTC offset of the site's timezone at the invoice date (Egypt is UTC+2, or +3 in DST)."""
	timezone_name = frappe.utils.get_system_timezone() or "Africa/Cairo"
	try:
		zone = ZoneInfo(timezone_name)
	except Exception:  # noqa: BLE001 - unknown zone falls back to Cairo
		zone = ZoneInfo("Africa/Cairo")
	moment = get_datetime(posting_date) if posting_date else now_datetime()
	if moment.tzinfo is None:
		moment = moment.replace(tzinfo=zone)
	return int(moment.utcoffset().total_seconds() // 60)


def get_build_config(settings=None, posting_date=None) -> BuildConfig:
	settings = settings or get_settings()
	return BuildConfig(
		activity_code=settings.activity_code or "",
		branch_id=settings.branch_id or "",
		default_item_type=settings.default_item_type or "EGS",
		default_unit_type=settings.default_unit_type or "EA",
		default_tax_type=settings.default_tax_type or "T1",
		tax_map={row.account_head: row.tax_type for row in (settings.tax_map or []) if row.account_head and row.tax_type},
		default_building_number=settings.default_building_number or "",
		site_timezone_offset_minutes=site_offset_minutes(posting_date),
	)


def get_credentials(settings=None) -> Credentials:
	settings = settings or get_settings()
	certificate = _read_private_file(settings.signing_certificate)
	private_key = _read_private_file(settings.private_key) if settings.private_key else None
	try:
		return load_credentials(
			certificate,
			settings.get_password("certificate_password", raise_exception=False),
			private_key,
			settings.get_password("private_key_password", raise_exception=False),
		)
	except SigningError:
		raise
	except Exception as error:  # noqa: BLE001
		raise SigningError(f"مش قادر أحمّل شهادة التوقيع: {error}") from error


def _read_private_file(file_url) -> bytes:
	"""Read an attached certificate/key. Files stay in the site's private files."""
	if not file_url:
		raise SigningError("مفيش ملف شهادة توقيع مرفوع في الإعدادات.")
	if isinstance(file_url, bytes):
		return file_url
	file_doc = frappe.get_doc("File", {"file_url": file_url})
	return file_doc.get_content()


def load_addresses(doc):
	"""Attach the company and customer addresses the builder expects."""
	company_address = getattr(doc, "company_address", None)
	if not company_address:
		company_address = _primary_address("Company", doc.company)
	if company_address:
		doc.company_address = frappe.get_doc("Address", company_address)

	customer_address = getattr(doc, "customer_address", None)
	if not customer_address and doc.get("customer"):
		customer_address = _primary_address("Customer", doc.customer)
	if customer_address:
		doc.customer_address = frappe.get_doc("Address", customer_address)
	return doc


def _primary_address(link_doctype, link_name):
	if not link_name:
		return None
	names = frappe.get_all(
		"Dynamic Link",
		filters={"link_doctype": link_doctype, "link_name": link_name, "parenttype": "Address"},
		pluck="parent",
		limit=1,
	)
	return names[0] if names else None


def log_submission(
	action,
	status,
	invoice=None,
	http_status=None,
	uuid=None,
	long_id=None,
	submission_uuid=None,
	internal_id=None,
	error=None,
	request_body=None,
	response_body=None,
	attempts=1,
	settings=None,
):
	"""Write one row to ETA Submission Log and return it."""
	settings = settings or get_settings()
	doc = frappe.get_doc(
		{
			"doctype": LOG_DOCTYPE,
			"timestamp": now_datetime(),
			"action": action,
			"status": status,
			"environment": settings.environment or "Sandbox",
			"invoice_doctype": getattr(invoice, "doctype", None),
			"invoice": getattr(invoice, "name", None),
			"company": getattr(invoice, "company", None) or settings.company,
			"http_status": http_status,
			"uuid": uuid,
			"long_id": long_id,
			"submission_uuid": submission_uuid,
			"internal_id": internal_id,
			"error": (error or "")[:2000] or None,
			"request_body": request_body,
			"response_body": response_body,
			"attempts": attempts,
		}
	)
	doc.insert(ignore_permissions=True)
	return doc


def update_invoice(doc, **values):
	"""Write ETA fields back onto a submitted invoice without touching modified."""
	for field, value in values.items():
		doc.db_set(field, value, update_modified=False)
