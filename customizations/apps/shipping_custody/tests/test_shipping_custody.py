"""Tests for the shipping and custody app.

Run them on a site that has ERPNext:

    bench --site site1.local run-tests --app shipping_custody

The cost, settlement and custody arithmetic needs nothing but the site. The
posting test needs a company, a supplier and an expense account, and skips
itself when it finds none.
"""

import frappe
from frappe.tests.utils import FrappeTestCase
from frappe.utils import flt, today

from shipping_custody.utils import (
	METHOD_FLAT,
	METHOD_MANUAL,
	METHOD_PERCENT,
	METHOD_WEIGHT,
	STATUS_IN_TRANSIT,
	custody_state,
	returned_fits,
	settlement_total,
	shipping_cost,
)


class TestShippingCost(FrappeTestCase):
	def test_flat_is_the_rate(self):
		self.assertEqual(shipping_cost(METHOD_FLAT, 45), 45.0)

	def test_weight_multiplies_the_rate(self):
		self.assertEqual(shipping_cost(METHOD_WEIGHT, 12.5, weight=4), 50.0)

	def test_percent_of_the_invoice_value(self):
		self.assertEqual(shipping_cost(METHOD_PERCENT, 2.5, invoice_value=800), 20.0)

	def test_manual_keeps_what_the_user_typed(self):
		self.assertEqual(shipping_cost(METHOD_MANUAL, 99, manual=37.5), 37.5)

	def test_rounds_to_two_decimals(self):
		self.assertEqual(shipping_cost(METHOD_WEIGHT, 0.333, weight=3), 1.0)


class TestSettlementTotal(FrappeTestCase):
	def test_adds_the_shipment_costs(self):
		self.assertEqual(settlement_total([{"cost": 10}, {"cost": 32.5}]), 42.5)

	def test_an_empty_settlement_is_zero(self):
		self.assertEqual(settlement_total([]), 0.0)


class TestCustodyState(FrappeTestCase):
	def test_expected_is_loaded_minus_sold_minus_returned(self):
		self.assertEqual(custody_state(10, 4, 3)["expected"], 3.0)

	def test_missing_stock_is_a_shortage(self):
		state = custody_state(10, 4, 3, actual=1)
		self.assertEqual(state["shortage"], 2.0)
		self.assertEqual(state["overage"], 0.0)

	def test_extra_stock_is_an_overage(self):
		state = custody_state(10, 4, 3, actual=5)
		self.assertEqual(state["overage"], 2.0)
		self.assertEqual(state["shortage"], 0.0)

	def test_a_full_shelf_has_no_difference(self):
		state = custody_state(10, 4, 6, actual=0)
		self.assertEqual(state["shortage"], 0.0)
		self.assertEqual(state["overage"], 0.0)

	def test_the_shelf_is_not_judged_when_it_was_not_counted(self):
		state = custody_state(10, 4, 0)
		self.assertEqual(state["shortage"], 0.0)
		self.assertEqual(state["overage"], 0.0)


class TestReturnedFits(FrappeTestCase):
	def test_a_normal_return_fits(self):
		self.assertTrue(returned_fits(10, 4, 6))

	def test_more_than_loaded_does_not_fit(self):
		self.assertFalse(returned_fits(10, 4, 7))


class TestShipmentPosting(FrappeTestCase):
	"""One shipment books one expense, and cancelling it takes the expense back."""

	def setUp(self):
		company = frappe.get_all("Company", limit=1, pluck="name")
		if not company:
			self.skipTest("no company on this site")
		self.company = company[0]
		self.expense_account = frappe.get_all(
			"Account",
			filters={"company": self.company, "is_group": 0, "account_type": "Expense Account"},
			limit=1,
			pluck="name",
		)
		if not self.expense_account:
			self.skipTest("no expense account on this site")
		self.supplier = frappe.get_all("Supplier", limit=1, pluck="name")
		if not self.supplier:
			self.skipTest("no supplier on this site")

		settings = frappe.get_doc("Shipping Settings")
		settings.company = self.company
		settings.shipping_expense_account = self.expense_account[0]
		settings.accrue_per_shipment = 1
		settings.save(ignore_permissions=True)

	def test_one_expense_per_shipment(self):
		shipping_company = frappe.get_doc(
			{
				"doctype": "Shipping Company",
				"company_name": "شركة اختبار {}".format(frappe.generate_hash(length=6)),
				"supplier": self.supplier[0],
				"expense_account": self.expense_account[0],
				"calculation_method": METHOD_FLAT,
				"rate": 40,
			}
		).insert(ignore_permissions=True)

		shipment = frappe.get_doc(
			{
				"doctype": "Shipment",
				"company": self.company,
				"shipping_company": shipping_company.name,
				"posting_date": today(),
				"status": STATUS_IN_TRANSIT,
			}
		)
		shipment.insert(ignore_permissions=True)
		self.assertEqual(flt(shipment.cost), 40.0)

		shipment.submit()
		self.assertTrue(shipment.journal_entry)
		journal = frappe.get_doc("Journal Entry", shipment.journal_entry)
		self.assertEqual(journal.docstatus, 1)
		self.assertEqual(flt(journal.total_debit), 40.0)

		# Running the same step again must not book a second expense.
		from shipping_custody import shipping

		self.assertEqual(shipping.post_expense(shipment), shipment.journal_entry)

		shipment.cancel()
		self.assertEqual(frappe.get_doc("Journal Entry", shipment.journal_entry).docstatus, 2)
