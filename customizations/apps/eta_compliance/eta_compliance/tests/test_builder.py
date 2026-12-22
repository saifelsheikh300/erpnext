"""Unit tests for the invoice -> ETA document builder."""

import unittest
from decimal import Decimal
from types import SimpleNamespace

from eta_compliance.builder import BuildConfig, BuildError, build_document, to_utc_timestamp


def make_invoice(**overrides):
	company_address = SimpleNamespace(
		address_line1="12 شارع التحرير", address_line2="", eta_building_number="12",
		state="Cairo", city="Cairo", pincode="11511",
	)
	customer_address = SimpleNamespace(
		address_line1="5 شارع الجيزة", address_line2="", eta_building_number="5",
		state="Giza", city="Dokki", pincode="",
	)
	items = [
		SimpleNamespace(
			item_code="SKU-1", item_name="منتج", qty=2, rate=100, amount=200,
			net_amount=200, discount_amount=0, eta_item_code="EG-100", eta_item_type="EGS", eta_unit_type="EA",
		),
		SimpleNamespace(
			item_code="SKU-2", item_name="منتج تاني", qty=1, rate=50, amount=50,
			net_amount=50, discount_amount=0, eta_item_code="", eta_item_type="", eta_unit_type="",
		),
	]
	taxes = [SimpleNamespace(account_head="VAT 14% - TC", rate=14, tax_amount=35, eta_tax_subtype="")]
	invoice = SimpleNamespace(
		doctype="Sales Invoice", name="SINV-0001", company="Test Co", company_tax_id="10201020102",
		customer="CUST-1", customer_name="عميل", tax_id="200000000",
		posting_date="2026-12-22", posting_time="10:30:00", currency="EGP", conversion_rate=1,
		net_total=250, total_taxes_and_charges=35, grand_total=285, discount_amount=0,
		items=items, taxes=taxes, company_address=company_address, customer_address=customer_address,
	)
	for key, value in overrides.items():
		setattr(invoice, key, value)
	return invoice


CONFIG = BuildConfig(activity_code="46201", branch_id="0", tax_map={"VAT 14% - TC": "T1"})


class TestBuilder(unittest.TestCase):
	def test_totals_match_the_invoice(self):
		document = build_document(make_invoice(), CONFIG)
		self.assertEqual(document["totalSalesAmount"], Decimal("250.00000"))
		self.assertEqual(document["netAmount"], Decimal("250.00000"))
		self.assertEqual(document["totalAmount"], Decimal("285.00000"))
		self.assertEqual(document["taxTotals"], [{"taxType": "T1", "amount": Decimal("35.00000")}])

	def test_tax_is_spread_over_the_lines(self):
		document = build_document(make_invoice(), CONFIG)
		first, second = document["invoiceLines"]
		self.assertEqual(first["taxableItems"][0]["amount"], Decimal("28.00000"))
		self.assertEqual(second["taxableItems"][0]["amount"], Decimal("7.00000"))
		self.assertEqual(first["total"], Decimal("228.00000"))

	def test_item_defaults_come_from_the_settings(self):
		document = build_document(make_invoice(), CONFIG)
		second = document["invoiceLines"][1]
		self.assertEqual(second["itemCode"], "SKU-2")
		self.assertEqual(second["itemType"], "EGS")
		self.assertEqual(second["unitType"], "EA")

	def test_document_header_fields(self):
		document = build_document(make_invoice(), CONFIG)
		self.assertEqual(document["documentType"], "i")
		self.assertEqual(document["documentTypeVersion"], "1.0")
		self.assertEqual(document["taxpayerActivityCode"], "46201")
		self.assertEqual(document["internalId"], "SINV-0001")
		self.assertEqual(document["issuer"]["address"]["branchId"], "0")
		self.assertEqual(document["receiver"]["type"], "B")
		self.assertEqual(document["dateTimeIssued"], "2026-12-22T08:30:00Z")

	def test_missing_activity_code_is_refused(self):
		with self.assertRaises(BuildError):
			build_document(make_invoice(), BuildConfig(activity_code="", branch_id="0"))

	def test_missing_building_number_is_refused(self):
		invoice = make_invoice()
		invoice.company_address.eta_building_number = ""
		invoice.company_address.address_line2 = ""
		with self.assertRaises(BuildError):
			build_document(invoice, CONFIG)

	def test_totals_that_disagree_with_erpnext_are_refused(self):
		with self.assertRaises(BuildError):
			build_document(make_invoice(grand_total=300), CONFIG)

	def test_foreign_currency_gets_the_egp_value(self):
		invoice = make_invoice(currency="USD", conversion_rate=50)
		document = build_document(invoice, CONFIG)
		unit_value = document["invoiceLines"][0]["unitValue"]
		self.assertEqual(unit_value["currencySold"], "USD")
		self.assertEqual(unit_value["amountEGP"], Decimal("5000.00000"))
		self.assertEqual(unit_value["currencyExchangeRate"], Decimal("50.00000"))

	def test_utc_conversion_uses_the_site_offset(self):
		self.assertEqual(to_utc_timestamp("2026-12-22", "10:30:00", 120), "2026-12-22T08:30:00Z")
		self.assertEqual(to_utc_timestamp("2026-07-01", "10:30:00", 180), "2026-07-01T07:30:00Z")
