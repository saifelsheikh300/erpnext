"""Tests for the EasyOrders bridge.

Run them on a site that has ERPNext:

    bench --site site1.local run-tests --app easyorders_bridge

The signature, phone and PKCE tests need nothing but the site. The order test
needs a company with a warehouse and an item, and is skipped when it finds none.
"""

import hashlib
import hmac
import json
import time
from unittest.mock import patch

import frappe
from frappe.tests.utils import FrappeTestCase

from easyorders_bridge import sync
from easyorders_bridge.oauth import pkce_pair
from easyorders_bridge.utils import (
	ORDER_MAP_DOCTYPE,
	event_already_seen,
	phone_tail,
	verify_webhook_signature,
)


def sign(body, secret, timestamp=None):
	timestamp = str(int(timestamp if timestamp is not None else time.time()))
	digest = hmac.new(secret.encode(), timestamp.encode() + b"." + body, hashlib.sha256).hexdigest()
	return {"X-EO-Timestamp": timestamp, "X-EO-Signature": digest}


class TestSignature(FrappeTestCase):
	secret = "eo_sec_test_do_not_use"

	def test_accepts_a_correct_signature(self):
		body = json.dumps({"event_id": "e1", "topic": "orders/created"}).encode()
		headers = sign(body, self.secret)
		self.assertTrue(verify_webhook_signature(body, headers, self.secret))

	def test_rejects_a_changed_body(self):
		body = json.dumps({"event_id": "e1"}).encode()
		headers = sign(body, self.secret)
		tampered = json.dumps({"event_id": "e2"}).encode()
		self.assertFalse(verify_webhook_signature(tampered, headers, self.secret))

	def test_rejects_a_wrong_secret(self):
		body = b'{"event_id":"e1"}'
		headers = sign(body, "another-secret")
		self.assertFalse(verify_webhook_signature(body, headers, self.secret))

	def test_rejects_an_old_timestamp(self):
		body = b'{"event_id":"e1"}'
		old = time.time() - 301
		headers = sign(body, self.secret, timestamp=old)
		self.assertFalse(verify_webhook_signature(body, headers, self.secret))

	def test_rejects_a_missing_secret_or_header(self):
		body = b'{"event_id":"e1"}'
		self.assertFalse(verify_webhook_signature(body, sign(body, self.secret), ""))
		self.assertFalse(verify_webhook_signature(body, {}, self.secret))


class TestHelpers(FrappeTestCase):
	def test_phone_tail_matches_both_formats(self):
		self.assertEqual(phone_tail("+201001234567"), phone_tail("01001234567"))
		self.assertEqual(phone_tail("+201001234567"), "1001234567")

	def test_phone_tail_of_nothing_is_empty(self):
		self.assertEqual(phone_tail(None), "")
		self.assertEqual(phone_tail(""), "")

	def test_pkce_pair_is_base64url_without_padding(self):
		verifier, challenge = pkce_pair()
		self.assertGreaterEqual(len(verifier), 43)
		self.assertEqual(len(challenge), 43)
		self.assertNotIn("=", verifier + challenge)
		self.assertNotEqual(verifier, challenge)

	def test_the_same_event_id_is_seen_once(self):
		event_id = "test-event-{}".format(frappe.generate_hash(length=10))
		self.assertFalse(event_already_seen(event_id))
		self.assertTrue(event_already_seen(event_id))


class TestOrderIsIdempotent(FrappeTestCase):
	"""The same EasyOrders order twice must leave one sales document behind."""

	def setUp(self):
		self.company = frappe.db.get_default("company") or frappe.db.get_value("Company", {}, "name")
		if not self.company:
			self.skipTest("no company on this site")
		self.warehouse = frappe.db.get_value(
			"Warehouse", {"company": self.company, "is_group": 0}, "name"
		)
		if not self.warehouse:
			self.skipTest("no warehouse on this site")

		self.item_code = "_EO-TEST-ITEM"
		if not frappe.db.exists("Item", self.item_code):
			item = frappe.new_doc("Item")
			item.item_code = self.item_code
			item.item_name = self.item_code
			item.item_group = "All Item Groups"
			item.stock_uom = frappe.db.get_value("UOM", {}, "name") or "Nos"
			item.is_stock_item = 0
			item.insert(ignore_permissions=True)

		settings = frappe.get_doc("EasyOrders Settings")
		settings.enabled = 1
		settings.mode = "Sales Order"
		settings.company = self.company
		settings.warehouse = self.warehouse
		settings.currency = frappe.db.get_value("Company", self.company, "default_currency") or "EGP"
		settings.auto_submit = 1
		settings.push_stock = 0
		settings.flags.ignore_permissions = True
		settings.save()

		self.order = {
			"id": "test-order-{}".format(frappe.generate_hash(length=8)),
			"number": 9001,
			"status": "confirmed",
			"payment_status": "pending_payment",
			"payment_method": "cod",
			"full_name": "عميل تجربة",
			"phone": "+201000000001",
			"city": "Cairo",
			"address": "شارع التجربة 1",
			"product_cost": 200,
			"shipping_cost": 0,
			"coupon_discount": 0,
			"total_cost": 200,
			"items": [{"product_id": "prod-1", "variant_id": None, "quantity": 2, "price": 100}],
		}

	def tearDown(self):
		frappe.set_user("Administrator")

	def test_two_calls_make_one_sales_order(self):
		product = {"id": "prod-1", "sku": self.item_code, "quantity": 10, "variants": []}
		with patch.object(sync.client, "get_product", return_value=product):
			first = sync.create_sales_document(self.order)
			second = sync.create_sales_document(self.order)
		self.assertEqual(first.name, second.name)
		orders = frappe.get_all(
			"Sales Order", filters={"po_no": "EO-9001"}, pluck="name"
		)
		self.assertEqual(len(orders), 1, "the same order made more than one Sales Order")
		mapping = frappe.get_doc(ORDER_MAP_DOCTYPE, self.order["id"])
		self.assertEqual(mapping.document_name, first.name)

	def test_an_unknown_sku_is_refused_with_a_clear_message(self):
		product = {"id": "prod-1", "sku": "_EO-NOT-THERE", "quantity": 0, "variants": []}
		with patch.object(sync.client, "get_product", return_value=product):
			with self.assertRaises(frappe.ValidationError):
				sync.create_sales_document(self.order)
