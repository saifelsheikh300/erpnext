"""The cheque lifecycle on a site: the entries it posts, and that it posts once.

Run them on a site that has ERPNext:

    bench --site site1.local run-tests --app accounting_extras

Each test is rolled back by FrappeTestCase, so nothing is left on the site.
"""

import frappe
from frappe.tests.utils import FrappeTestCase
from frappe.utils import add_days, flt, nowdate

from accounting_extras.calc import STATUS_COLLECTED, STATUS_RETURNED
from accounting_extras.tests.fixtures import (
	ensure_settings,
	ledger_totals,
	make_cheque,
	prepare_company,
)


class ChequeTestCase(FrappeTestCase):
	def setUp(self):
		self.context = prepare_company()
		if not self.context or self.context.get("missing"):
			self.skipTest("no company with receivable/payable/bank/expense/equity accounts on this site")
		ensure_settings(self.context)

	def tearDown(self):
		frappe.set_user("Administrator")


class TestChequeValidation(ChequeTestCase):
	def test_the_party_type_follows_the_direction(self):
		cheque = make_cheque(self.context, direction="Outgoing")
		self.assertEqual(cheque.party_type, "Supplier")

	def test_a_due_date_before_the_cheque_date_is_refused(self):
		cheque = frappe.new_doc("Cheque")
		cheque.direction = "Incoming"
		cheque.cheque_no = "AE-T-BAD-DATE"
		cheque.company = self.context["company"]
		cheque.party_type = "Customer"
		cheque.party = frappe.db.get_value("Customer", {}, "name")
		cheque.amount = 100
		cheque.cheque_date = nowdate()
		cheque.due_date = add_days(nowdate(), -3)
		with self.assertRaises(frappe.ValidationError):
			cheque.insert()

	def test_the_same_cheque_number_twice_is_refused(self):
		first = make_cheque(self.context, cheque_no="AE-T-DUPLICATE")
		second = frappe.new_doc("Cheque")
		second.direction = "Incoming"
		second.cheque_no = first.cheque_no
		second.company = self.context["company"]
		second.party_type = "Customer"
		second.party = first.party
		second.amount = 100
		second.cheque_date = nowdate()
		second.flags.ignore_permissions = True
		with self.assertRaises(frappe.ValidationError):
			second.insert()

	def test_the_amount_cannot_change_after_posting(self):
		cheque = make_cheque(self.context)
		doc = frappe.get_doc("Cheque", cheque.name)
		doc.amount = flt(doc.amount) + 100
		with self.assertRaises(frappe.ValidationError):
			doc.save()


class TestCollection(ChequeTestCase):
	def test_collecting_posts_one_payment_entry_that_settles_the_party(self):
		cheque = make_cheque(self.context, amount=1250)
		result = cheque.collect()
		entry = frappe.get_doc("Payment Entry", result["payment_entry"])

		self.assertEqual(entry.docstatus, 1)
		self.assertEqual(entry.payment_type, "Receive")
		self.assertEqual(entry.party, cheque.party)
		self.assertEqual(flt(entry.paid_amount), 1250)
		self.assertEqual(frappe.db.get_value("Cheque", cheque.name, "status"), STATUS_COLLECTED)
		totals = ledger_totals("Payment Entry", entry.name)
		self.assertEqual(totals["debit"], totals["credit"], "the Payment Entry is not balanced")

	def test_collecting_twice_posts_one_entry(self):
		cheque = make_cheque(self.context)
		first = cheque.collect()
		second = frappe.get_doc("Cheque", cheque.name).collect()

		self.assertEqual(first["payment_entry"], second["payment_entry"])
		self.assertTrue(second.get("already_posted"))
		entries = frappe.get_all(
			"Payment Entry", filters={"party": cheque.party, "paid_amount": cheque.amount}
		)
		self.assertEqual(len(entries), 1, "the second click posted a second Payment Entry")

	def test_the_payment_entry_cannot_be_cancelled_from_under_the_cheque(self):
		cheque = make_cheque(self.context)
		result = cheque.collect()
		entry = frappe.get_doc("Payment Entry", result["payment_entry"])
		with self.assertRaises(frappe.ValidationError):
			entry.cancel()

	def test_a_collected_cheque_cannot_be_cancelled(self):
		cheque = make_cheque(self.context)
		cheque.collect()
		with self.assertRaises(frappe.ValidationError):
			frappe.get_doc("Cheque", cheque.name).cancel()


class TestReturn(ChequeTestCase):
	def test_a_return_reverses_the_collection_exactly(self):
		cheque = make_cheque(self.context, amount=800)
		collected = cheque.collect()
		result = frappe.get_doc("Cheque", cheque.name).mark_returned(reason="رصيد غير كافي")

		reversal = frappe.get_doc("Journal Entry", result["reversal_journal_entry"])
		self.assertEqual(reversal.docstatus, 1)
		self.assertEqual(frappe.db.get_value("Cheque", cheque.name, "status"), STATUS_RETURNED)

		collected_ledger = ledger_totals("Payment Entry", collected["payment_entry"])
		reversal_ledger = ledger_totals("Journal Entry", reversal.name)
		self.assertEqual(collected_ledger["debit"], reversal_ledger["credit"])
		self.assertEqual(collected_ledger["credit"], reversal_ledger["debit"])

	def test_the_return_fees_are_an_expense_of_their_own(self):
		cheque = make_cheque(self.context, amount=800)
		cheque.collect()
		result = frappe.get_doc("Cheque", cheque.name).mark_returned(reason="مرتجع", fees=150)

		fees = frappe.get_doc("Journal Entry", result["fees_journal_entry"])
		self.assertEqual(fees.docstatus, 1)
		totals = ledger_totals("Journal Entry", fees.name)
		self.assertEqual(totals["debit"], 150)
		self.assertEqual(totals["credit"], 150)

	def test_a_return_twice_posts_nothing_new(self):
		cheque = make_cheque(self.context)
		cheque.collect()
		frappe.get_doc("Cheque", cheque.name).mark_returned(reason="first")
		with self.assertRaises(frappe.ValidationError):
			frappe.get_doc("Cheque", cheque.name).mark_returned(reason="second")

	def test_a_cheque_returned_before_collection_posts_no_reversal(self):
		cheque = make_cheque(self.context)
		result = frappe.get_doc("Cheque", cheque.name).mark_returned(reason="رجع قبل الإيداع")
		self.assertIsNone(result["reversal_journal_entry"])
		self.assertEqual(frappe.db.get_value("Cheque", cheque.name, "status"), STATUS_RETURNED)
