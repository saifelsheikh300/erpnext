"""Whitelisted actions behind the buttons: send, refresh status, retry, cancel."""

import json

import frappe
from frappe import _
from frappe.utils import now_datetime

from eta_compliance import builder, utils
from eta_compliance.client import ETAClient, ETAError
from eta_compliance.signing import SigningError, add_signature, dumps_document


# --------------------------------------------------------------------------- #
# Send
# --------------------------------------------------------------------------- #

@frappe.whitelist()
def send_invoice(doctype, name, force=0):
	"""Sign one invoice and submit it to ETA. Returns what ETA said."""
	settings = utils.get_settings()
	_check_ready(settings)

	if doctype not in utils.INVOICE_DOCTYPES:
		frappe.throw(_("النوع {0} مش مدعوم.").format(doctype))

	invoice = frappe.get_doc(doctype, name)
	if invoice.docstatus != 1:
		frappe.throw(_("الفاتورة لازم تكون مرحّلة (Submitted) قبل الإرسال للضرائب."))
	if invoice.get("eta_uuid") and not int(force or 0):
		frappe.throw(
			_("الفاتورة دي اتبعتت قبل كده (UUID: {0}). لو محتاج تبعتها تاني استخدم «إعادة الإرسال».").format(
				invoice.eta_uuid
			)
		)
	if settings.company and invoice.company != settings.company:
		frappe.throw(
			_("الفاتورة لشركة {0} والإعدادات متظبطة على {1}. الفاتورة الإلكترونية بتتظبط لشركة واحدة في الموقع.").format(
				invoice.company, settings.company
			)
		)

	config = utils.get_build_config(settings, invoice.posting_date)
	utils.load_addresses(invoice)

	try:
		document = builder.build_document(invoice, config)
	except builder.BuildError as error:
		utils.log_submission("Submit", "Failed", invoice=invoice, error=str(error), settings=settings)
		frappe.throw(str(error))

	try:
		add_signature(document, utils.get_credentials(settings))
	except SigningError as error:
		utils.log_submission("Submit", "Failed", invoice=invoice, error=str(error), settings=settings)
		frappe.throw(str(error))

	payload = json.loads(dumps_document(document))
	client = ETAClient(settings)

	try:
		response = client.submit([payload])
	except ETAError as error:
		utils.log_submission(
			"Submit",
			"Failed",
			invoice=invoice,
			http_status=error.status,
			error=str(error),
			request_body=dumps_document(document),
			settings=settings,
		)
		frappe.throw(str(error))

	accepted = (response.get("acceptedDocuments") or [{}])[0]
	rejected = (response.get("rejectedDocuments") or [{}])[0]
	submission_uuid = response.get("submissionUUID")

	if accepted.get("uuid"):
		utils.log_submission(
			"Submit",
			"Submitted",
			invoice=invoice,
			uuid=accepted.get("uuid"),
			long_id=accepted.get("longId"),
			submission_uuid=submission_uuid,
			internal_id=accepted.get("internalId"),
			request_body=dumps_document(document),
			response_body=json.dumps(response, ensure_ascii=False),
			settings=settings,
		)
		utils.update_invoice(
			invoice,
			eta_uuid=accepted.get("uuid"),
			eta_long_id=accepted.get("longId"),
			eta_status="Submitted",
			eta_last_sent=now_datetime(),
			eta_last_error=None,
		)
		return {"ok": True, "status": "Submitted", "uuid": accepted.get("uuid"), "long_id": accepted.get("longId")}

	message = _rejection_message(rejected)
	utils.log_submission(
		"Submit",
		"Rejected",
		invoice=invoice,
		submission_uuid=submission_uuid,
		internal_id=rejected.get("internalId"),
		error=message,
		request_body=dumps_document(document),
		response_body=json.dumps(response, ensure_ascii=False),
		settings=settings,
	)
	utils.update_invoice(invoice, eta_status="Rejected", eta_last_error=message[:500])
	frappe.throw(_("ETA رفضت الفاتورة: {0}").format(message))


def _rejection_message(rejected):
	error = rejected.get("error") or {}
	if isinstance(error, dict):
		parts = [error.get("message") or error.get("code") or ""]
		for detail in error.get("details") or []:
			if isinstance(detail, dict):
				parts.append(f"{detail.get('target') or ''}: {detail.get('message') or ''}".strip(": "))
		return " | ".join(part for part in parts if part) or "رفض بدون رسالة"
	return str(error)


# --------------------------------------------------------------------------- #
# Status / retry / cancel
# --------------------------------------------------------------------------- #

@frappe.whitelist()
def check_status(doctype, name):
	"""Ask ETA about one document and copy the answer onto the invoice."""
	settings = utils.get_settings()
	_check_ready(settings)
	invoice = frappe.get_doc(doctype, name)
	uuid = invoice.get("eta_uuid")
	if not uuid:
		frappe.throw(_("الفاتورة دي ملهاش UUID عند ETA — ابعتها الأول."))

	client = ETAClient(settings)
	try:
		details = client.document_details(uuid)
	except ETAError as error:
		frappe.throw(str(error))

	status = (details.get("status") or "").lower() or "unknown"
	validation = details.get("validationResults") or {}
	errors = _validation_errors(validation)
	utils.log_submission(
		"Status",
		_status_label(status),
		invoice=invoice,
		uuid=uuid,
		http_status=200,
		error="; ".join(errors)[:2000] or None,
		response_body=json.dumps(details, ensure_ascii=False)[:200000],
		settings=settings,
	)
	utils.update_invoice(
		invoice,
		eta_status=_status_label(status),
		eta_last_error=("; ".join(errors)[:500] or None),
	)
	return {"ok": True, "status": _status_label(status), "errors": errors}


def _validation_errors(validation):
	errors = []
	for item in validation.get("validationSteps") or []:
		if str(item.get("status", "")).lower() == "invalid":
			for error in item.get("error") or []:
				if isinstance(error, dict):
					errors.append(f"{error.get('target') or ''}: {error.get('message') or error.get('code') or ''}".strip(": "))
	return errors


def _status_label(status):
	return {
		"submitted": "Submitted",
		"valid": "Valid",
		"invalid": "Invalid",
		"rejected": "Rejected",
		"cancelled": "Cancelled",
	}.get(status, status.title() or "Unknown")


@frappe.whitelist()
def retry(log_name):
	"""Re-send the invoice behind a log row."""
	log = frappe.get_doc(utils.LOG_DOCTYPE, log_name)
	if not (log.invoice_doctype and log.invoice):
		frappe.throw(_("السطر ده مش مربوط بفاتورة."))
	return send_invoice(log.invoice_doctype, log.invoice, force=1)


@frappe.whitelist()
def cancel_document(doctype, name, reason=None):
	"""Cancel the document at ETA (status=cancelled) and record it."""
	settings = utils.get_settings()
	_check_ready(settings)
	invoice = frappe.get_doc(doctype, name)
	uuid = invoice.get("eta_uuid")
	if not uuid:
		frappe.throw(_("الفاتورة دي ملهاش UUID عند ETA."))
	if not reason:
		frappe.throw(_("لازم تكتب سبب الإلغاء — ETA بتطلبه."))

	client = ETAClient(settings)
	try:
		client.cancel(uuid, reason)
	except ETAError as error:
		utils.log_submission("Cancel", "Failed", invoice=invoice, uuid=uuid, error=str(error), settings=settings)
		frappe.throw(str(error))

	utils.log_submission("Cancel", "Cancelled", invoice=invoice, uuid=uuid, http_status=200, settings=settings)
	utils.update_invoice(invoice, eta_status="Cancelled")
	return {"ok": True, "status": "Cancelled"}


@frappe.whitelist()
def test_connection():
	"""Log in to ETA and return the token lifetime. Used by the settings button."""
	settings = utils.get_settings()
	try:
		token = ETAClient(settings).access_token(force=True)
	except ETAError as error:
		frappe.throw(str(error))
	return {"ok": True, "environment": settings.environment, "token_received": bool(token)}


# --------------------------------------------------------------------------- #
# Document events
# --------------------------------------------------------------------------- #

def auto_send(doc, method=None):
	"""on_submit hook: queue a submission when the switch is on."""
	settings = utils.get_settings()
	if not (settings.enabled and settings.auto_send_on_submit):
		return
	if doc.docstatus != 1 or doc.get("eta_uuid"):
		return
	frappe.enqueue(
		"eta_compliance.api.send_invoice",
		queue="short",
		doctype=doc.doctype,
		name=doc.name,
		force=0,
		enqueue_after_commit=True,
	)


def on_invoice_cancel(doc, method=None):
	"""on_cancel hook: cancel at ETA too, when the switch is on."""
	settings = utils.get_settings()
	if not (settings.enabled and settings.cancel_on_erpnext_cancel and doc.get("eta_uuid")):
		return
	try:
		cancel_document(doc.doctype, doc.name, reason=_("Invoice cancelled in ERPNext"))
	except Exception:  # noqa: BLE001 - a cancel must never block the ERP cancel
		frappe.log_error(title=f"ETA cancel failed for {doc.name}")


def _check_ready(settings):
	if not settings.enabled:
		frappe.throw(_("الفاتورة الإلكترونية مش مفعّلة. فعّلها من إعدادات ETA."))
	for field, label in (
		("client_id", "Client ID"),
		("company", "الشركة"),
		("activity_code", "Activity Code"),
		("branch_id", "Branch ID"),
	):
		if not settings.get(field):
			frappe.throw(_("ناقص في إعدادات ETA: {0}").format(label))
