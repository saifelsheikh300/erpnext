"""QR payload for printed invoices and receipts.

What ETA documents say
----------------------
For B2B e-invoices the official QR and PDF come from ETA itself: the printout
is fetched from ``GET /api/v1.0/documents/{uuid}/pdf`` and carries ETA's own
QR. Nothing has to be generated locally for those.

For e-receipts the SDK exposes the QR through the Integration Toolkit
(``POST /toolkit/qrcode``), which takes the receipt JSON with its UUID and
returns ``qrCode`` (the string to encode) plus ``qrCodeImageBase64``.

So the app's default path is: store what ETA gives back, print that.

The TLV builder below is for the case where a QR has to be drawn locally (a
thermal receipt printer without a network round trip, for example).

TODO(saif): the tag numbers below are the e-receipt QR layout used by the
Egyptian community (seller name, VAT number, timestamp, total, VAT total). The
public SDK pages reachable today only describe the toolkit call, not the tag
table, so confirm these five tags against ETA's e-receipt QR spec before
relying on them on real receipts. Until then the toolkit/PDF QR is the safe
path.
"""

import base64

# tag -> field, per the e-receipt QR layout described in the module docstring.
RECEIPT_TAGS = {
	1: "seller_name",
	2: "vat_number",
	3: "timestamp",
	4: "total_amount",
	5: "vat_amount",
}


def tlv(tag: int, value: str) -> bytes:
	"""One TLV element: tag byte, one length byte, UTF-8 value."""
	payload = (value or "").encode("utf-8")
	if len(payload) > 255:
		payload = payload[:255]
	return bytes([tag, len(payload)]) + payload


def build_tlv(values: dict) -> bytes:
	"""Encode ``{tag_number: text}`` into TLV bytes, in tag order."""
	return b"".join(tlv(tag, values[tag]) for tag in sorted(values))


def receipt_qr_payload(receipt: dict) -> str:
	"""Base64 TLV payload for a receipt QR, from receipt-shaped values.

	``receipt`` uses the keys in ``RECEIPT_TAGS`` (seller_name, vat_number,
	timestamp, total_amount, vat_amount). Missing values become empty strings so
	the tag order never shifts.
	"""
	values = {tag: str(receipt.get(name) or "") for tag, name in RECEIPT_TAGS.items()}
	return base64.b64encode(build_tlv(values)).decode("ascii")
