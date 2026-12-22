"""CADES-BES signatures and canonical serialization for ETA documents.

ETA requires every submitted document to carry a CADES-BES (CMS/PKCS#7
SignedData) signature made with the taxpayer's eSeal certificate: RSA, SHA-256,
detached, over the *canonical* serialization of the document. The base64 form of
that CMS structure goes into ``document.signatures[0].value``.

Sources (Egyptian Tax Authority SDK):
  - /signature-creation/              steps 1-5 of the signing process
  - /document-serialization-approach/ the canonical form the hash is taken over

The CMS structure is built here with a small DER encoder, so the only crypto
dependency is ``cryptography``, which ships with frappe.
"""

import base64
import datetime
import hashlib
import json
from dataclasses import dataclass, field
from decimal import Decimal

# --------------------------------------------------------------------------- #
# Canonical serialization (ETA "Document Serialization Approach")
# --------------------------------------------------------------------------- #

def _stringify(value) -> str:
	"""Render one leaf value exactly as it appears in the document."""
	if isinstance(value, Decimal):
		# No exponent, no trailing-zero stripping: 0.0 stays "0.0".
		return format(value, "f")
	if isinstance(value, bool):
		return "true" if value else "false"
	if isinstance(value, float):
		return repr(value)
	return str(value)


def serialize_document(document) -> str:
	"""Return the canonical string ETA hashes before signing.

	Rules, straight from the ETA page:
	  * property names are upper-cased;
	  * names and leaf values are wrapped in double quotes;
	  * a JSON array is prefixed once with its own name, then every element is
	    prefixed with the same name again;
	  * values are used verbatim, never re-formatted.

	The document root is the single document object, not the submission.
	"""
	parts: list[str] = []
	_serialize_into(document, parts)
	return "".join(parts)


def _serialize_into(node, parts: list[str]) -> None:
	if isinstance(node, dict):
		for name, value in node.items():
			key = f'"{name.upper()}"'
			if isinstance(value, dict):
				parts.append(key)
				_serialize_into(value, parts)
			elif isinstance(value, (list, tuple)):
				parts.append(key)
				for element in value:
					parts.append(key)
					if isinstance(element, (dict, list, tuple)):
						_serialize_into(element, parts)
					else:
						parts.append(f'"{_stringify(element)}"')
			else:
				parts.append(key)
				parts.append(f'"{_stringify(value)}"')
	elif isinstance(node, (list, tuple)):
		for element in node:
			_serialize_into(element, parts)
	else:
		parts.append(f'"{_stringify(node)}"')


def document_hash(document) -> bytes:
	"""SHA-256 over the canonical form, as bytes."""
	return hashlib.sha256(serialize_document(document).encode("utf-8")).digest()


# --------------------------------------------------------------------------- #
# Minimal DER encoder (only what a CMS SignedData needs)
# --------------------------------------------------------------------------- #

def _der_length(length: int) -> bytes:
	if length < 0x80:
		return bytes([length])
	encoded = length.to_bytes((length.bit_length() + 7) // 8, "big")
	return bytes([0x80 | len(encoded)]) + encoded


def _der(tag: int, payload: bytes) -> bytes:
	return bytes([tag]) + _der_length(len(payload)) + payload


def _der_integer(value: int) -> bytes:
	if value == 0:
		body = b"\x00"
	else:
		body = value.to_bytes((value.bit_length() + 8) // 8, "big")
		if body[0] & 0x80:
			body = b"\x00" + body
	return _der(0x02, body)


def _der_oid(dotted: str) -> bytes:
	parts = [int(part) for part in dotted.split(".")]
	body = bytes([40 * parts[0] + parts[1]])
	for part in parts[2:]:
		chunk = [part & 0x7F]
		part >>= 7
		while part:
			chunk.append(0x80 | (part & 0x7F))
			part >>= 7
		body += bytes(reversed(chunk))
	return _der(0x06, body)


def _der_octet_string(value: bytes) -> bytes:
	return _der(0x04, value)


def _der_null() -> bytes:
	return b"\x05\x00"


def _der_sequence(*items: bytes) -> bytes:
	return _der(0x30, b"".join(items))


def _der_set(*items: bytes) -> bytes:
	return _der(0x31, b"".join(items))


def _der_context(number: int, payload: bytes, constructed: bool = True) -> bytes:
	return _der((0xA0 if constructed else 0x80) | number, payload)


def _der_utc_time(moment: datetime.datetime) -> bytes:
	text = moment.astimezone(datetime.timezone.utc).strftime("%y%m%d%H%M%SZ")
	return _der(0x17, text.encode("ascii"))


OID_DATA = "1.2.840.113549.1.7.1"
OID_SIGNED_DATA = "1.2.840.113549.1.7.2"
OID_SHA256 = "2.16.840.1.101.3.4.2.1"
OID_SHA256_WITH_RSA = "1.2.840.113549.1.1.11"
OID_ATTR_CONTENT_TYPE = "1.2.840.113549.1.9.3"
OID_ATTR_MESSAGE_DIGEST = "1.2.840.113549.1.9.4"
OID_ATTR_SIGNING_TIME = "1.2.840.113549.1.9.5"


# --------------------------------------------------------------------------- #
# Credentials
# --------------------------------------------------------------------------- #

@dataclass
class Credentials:
	"""The eSeal certificate and its private key, ready to sign."""

	certificate: object
	private_key: object
	chain: list = field(default_factory=list)


class SigningError(Exception):
	pass


def load_credentials(
	certificate: bytes,
	certificate_password: str | None = None,
	private_key: bytes | None = None,
	private_key_password: str | None = None,
) -> Credentials:
	"""Load a .p12/.pfx (certificate + key together) or a PEM certificate/key pair.

	ETA issues the signing material as a PKCS#12 file, so that is the normal
	path. PEM is supported for people who exported the pair themselves.
	"""
	from cryptography import x509
	from cryptography.hazmat.primitives import serialization
	from cryptography.hazmat.primitives.serialization import pkcs12

	if not certificate:
		raise SigningError("مفيش شهادة توقيع في الإعدادات.")

	password = (certificate_password or "").encode() or None

	if private_key is None:
		try:
			key, cert, extra = pkcs12.load_key_and_certificates(certificate, password)
		except Exception as error:  # noqa: BLE001 - surface as a readable message
			raise SigningError(f"مش قادر أقرا ملف الشهادة (PKCS#12): {error}") from error
		if key is None or cert is None:
			raise SigningError("ملف الشهادة مفيهوش مفتاح خاص. لو المفتاح على توكن، محتاج تصدّره الأول.")
		return Credentials(certificate=cert, private_key=key, chain=list(extra or []))

	cert = x509.load_pem_x509_certificate(certificate)
	key_password = (private_key_password or "").encode() or None
	key = serialization.load_pem_private_key(private_key, password=key_password)
	return Credentials(certificate=cert, private_key=key, chain=[])


# --------------------------------------------------------------------------- #
# Signing
# --------------------------------------------------------------------------- #

def cades_bes_sign(payload: bytes, credentials: Credentials, signing_time: datetime.datetime | None = None) -> bytes:
	"""Return a detached CADES-BES (CMS SignedData) over ``payload``, DER encoded."""
	from cryptography.hazmat.primitives import hashes, serialization
	from cryptography.hazmat.primitives.asymmetric import padding

	cert = credentials.certificate
	moment = signing_time or datetime.datetime.now(datetime.timezone.utc)

	attributes = [
		_der_sequence(
			_der_oid(OID_ATTR_CONTENT_TYPE),
			_der_set(_der_oid(OID_DATA)),
		),
		_der_sequence(
			_der_oid(OID_ATTR_MESSAGE_DIGEST),
			_der_set(_der_octet_string(hashlib.sha256(payload).digest())),
		),
		_der_sequence(
			_der_oid(OID_ATTR_SIGNING_TIME),
			_der_set(_der_utc_time(moment)),
		),
	]
	attributes_content = b"".join(attributes)
	# Signed as a SET OF (tag 31), embedded as [0] IMPLICIT.
	signed_attrs_for_digest = _der(0x31, attributes_content)

	signature = credentials.private_key.sign(signed_attrs_for_digest, padding.PKCS1v15(), hashes.SHA256())

	signer_info = _der_sequence(
		_der_integer(1),  # version
		_der_sequence(
			cert.issuer.public_bytes(),
			_der_integer(cert.serial_number),
		),
		_der_sequence(_der_oid(OID_SHA256), _der_null()),
		_der_context(0, attributes_content),
		_der_sequence(_der_oid(OID_SHA256_WITH_RSA), _der_null()),
		_der_octet_string(signature),
	)

	certificates = b"".join(
		item.public_bytes(serialization.Encoding.DER) for item in [cert, *credentials.chain]
	)

	signed_data = _der_sequence(
		_der_integer(1),  # version
		_der_set(_der_sequence(_der_oid(OID_SHA256), _der_null())),  # digestAlgorithms
		_der_sequence(_der_oid(OID_DATA)),  # encapContentInfo, detached
		_der_context(0, certificates),  # certificates [0] IMPLICIT
		_der_set(signer_info),  # signerInfos
	)

	return _der_sequence(_der_oid(OID_SIGNED_DATA), _der_context(0, signed_data))


def sign_document(document, credentials: Credentials, signing_time=None) -> str:
	"""Sign one document and return the base64 value ETA expects."""
	payload = serialize_document(document).encode("utf-8")
	return base64.b64encode(cades_bes_sign(payload, credentials, signing_time)).decode("ascii")


def add_signature(document: dict, credentials: Credentials, signature_type: str = "I") -> dict:
	"""Attach the Issuer signature to the document (mutates and returns it)."""
	value = sign_document(document, credentials)
	document["signatures"] = [{"type": signature_type, "value": value}]
	return document


def dumps_document(document: dict) -> str:
	"""JSON text of the signed document, with Decimals kept as plain numbers."""
	return json.dumps(document, ensure_ascii=False, default=_json_default)


def _json_default(value):
	if isinstance(value, Decimal):
		return float(value)
	raise TypeError(f"Not JSON serializable: {type(value)!r}")
