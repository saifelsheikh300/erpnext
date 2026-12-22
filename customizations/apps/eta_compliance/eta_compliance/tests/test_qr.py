"""Unit tests for the TLV QR payload."""

import base64
import unittest

from eta_compliance.qr import build_tlv, receipt_qr_payload, tlv


class TestQR(unittest.TestCase):
	def test_one_element_is_tag_length_value(self):
		self.assertEqual(tlv(1, "AB"), b"\x01\x02AB")

	def test_tags_are_written_in_order(self):
		self.assertEqual(build_tlv({3: "C", 1: "A"}), b"\x01\x01A\x03\x01C")

	def test_receipt_payload_is_base64_of_the_tags(self):
		payload = receipt_qr_payload(
			{
				"seller_name": "شركة",
				"vat_number": "10201020102",
				"timestamp": "2026-12-22T08:30:00Z",
				"total_amount": "285.00",
				"vat_amount": "35.00",
			}
		)
		raw = base64.b64decode(payload)
		self.assertTrue(raw.startswith(b"\x01"))
		self.assertIn("10201020102".encode(), raw)

	def test_missing_values_keep_the_tag_order(self):
		payload = receipt_qr_payload({"vat_number": "10201020102"})
		raw = base64.b64decode(payload)
		self.assertEqual(raw[:2], b"\x01\x00")
