"""Unit tests for the canonical form and the CADES-BES signature.

These tests need nothing from the site: they run on plain objects, so
`bench --site <site> run-tests --module eta_compliance.tests.test_signing`
works on any bench, and so does `python -m unittest` in the app folder.
"""

import base64
import datetime
import shutil
import subprocess
import tempfile
import unittest
from decimal import Decimal

from eta_compliance.signing import (
	add_signature,
	cades_bes_sign,
	load_credentials,
	serialize_document,
)


class TestCanonicalSerialization(unittest.TestCase):
	def test_names_are_upper_case_and_values_quoted(self):
		document = {"internalId": "SINV-1", "documentType": "i"}
		self.assertEqual(serialize_document(document), '"INTERNALID""SINV-1""DOCUMENTTYPE""i"')

	def test_numbers_keep_the_exact_document_value(self):
		document = {"totalAmount": Decimal("200.00000"), "quantity": Decimal("2")}
		self.assertEqual(serialize_document(document), '"TOTALAMOUNT""200.00000""QUANTITY""2"')

	def test_array_name_is_repeated_for_every_element(self):
		document = {"taxTotals": [{"taxType": "T1"}, {"taxType": "T4"}]}
		self.assertEqual(
			serialize_document(document),
			'"TAXTOTALS""TAXTOTALS""TAXTYPE""T1""TAXTOTALS""TAXTYPE""T4"',
		)

	def test_nested_object_has_no_extra_wrapping(self):
		document = {"issuer": {"type": "B", "id": "102"}}
		self.assertEqual(serialize_document(document), '"ISSUER""TYPE""B""ID""102"')

	def test_arabic_text_is_kept_verbatim(self):
		document = {"name": "شركة تجربة"}
		self.assertEqual(serialize_document(document), '"NAME""شركة تجربة"')


class TestSignature(unittest.TestCase):
	@classmethod
	def setUpClass(cls):
		try:
			from cryptography import x509
			from cryptography.hazmat.primitives import hashes, serialization
			from cryptography.hazmat.primitives.asymmetric import rsa
			from cryptography.hazmat.primitives.serialization import pkcs12
			from cryptography.x509.oid import NameOID
		except ImportError as error:  # pragma: no cover - cryptography ships with frappe
			raise unittest.SkipTest(f"cryptography not available: {error}")

		cls.tmp = tempfile.mkdtemp(prefix="eta-sign-")
		key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
		name = x509.Name(
			[
				x509.NameAttribute(NameOID.COUNTRY_NAME, "EG"),
				x509.NameAttribute(NameOID.ORGANIZATION_NAME, "ETA Compliance Tests"),
				x509.NameAttribute(NameOID.COMMON_NAME, "eSeal Test"),
			]
		)
		now = datetime.datetime.now(datetime.timezone.utc)
		cert = (
			x509.CertificateBuilder()
			.subject_name(name)
			.issuer_name(name)
			.public_key(key.public_key())
			.serial_number(0x0123456789ABCDEF)
			.not_valid_before(now - datetime.timedelta(days=1))
			.not_valid_after(now + datetime.timedelta(days=365))
			.sign(key, hashes.SHA256())
		)
		cls.certificate = cert
		cls.p12 = pkcs12.serialize_key_and_certificates(
			b"eta-test", key, cert, None, serialization.BestAvailableEncryption(b"pass")
		)

	def test_pkcs12_is_loaded_with_its_key(self):
		credentials = load_credentials(self.p12, "pass")
		self.assertIsNotNone(credentials.private_key)
		self.assertEqual(credentials.certificate.serial_number, 0x0123456789ABCDEF)

	def test_wrong_password_is_reported_clearly(self):
		from eta_compliance.signing import SigningError

		with self.assertRaises(SigningError):
			load_credentials(self.p12, "wrong")

	def test_signature_verifies_with_openssl(self):
		if not shutil.which("openssl"):
			self.skipTest("openssl is not installed here")
		payload = serialize_document({"internalId": "SINV-1", "totalAmount": Decimal("228.00000")}).encode()
		credentials = load_credentials(self.p12, "pass")
		signature = cades_bes_sign(payload, credentials)

		with tempfile.NamedTemporaryFile(suffix=".der", delete=False) as sig_file:
			sig_file.write(signature)
		with tempfile.NamedTemporaryFile(suffix=".txt", delete=False) as data_file:
			data_file.write(payload)

		result = subprocess.run(
			[
				"openssl", "cms", "-verify", "-inform", "DER",
				"-in", sig_file.name, "-content", data_file.name,
				"-binary", "-noverify", "-out", "/dev/null",
			],
			capture_output=True,
			text=True,
			check=False,
		)
		self.assertEqual(result.returncode, 0, result.stderr)

	def test_signature_is_base64_and_excludes_the_signatures_section(self):
		credentials = load_credentials(self.p12, "pass")
		document = {"internalId": "SINV-2"}
		before = serialize_document(document)
		add_signature(document, credentials)

		self.assertIn("signatures", document)
		self.assertEqual(document["signatures"][0]["type"], "I")
		base64.b64decode(document["signatures"][0]["value"])  # raises if not base64
		self.assertEqual(serialize_document({k: v for k, v in document.items() if k != "signatures"}), before)
