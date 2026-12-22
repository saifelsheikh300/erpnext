"""The rules that decide a number or a status, tested without a site.

Run them anywhere, no bench and no database:

    python3 -m unittest accounting_extras.tests.test_calc

On a site, the same file runs with the rest:

    bench --site site1.local run-tests --app accounting_extras
"""

import unittest
from datetime import date

from accounting_extras.calc import (
	STATUS_COLLECTED,
	STATUS_RECEIVED,
	STATUS_RETURNED,
	STATUS_UNDER_COLLECTION,
	CalcError,
	allocate,
	assert_balanced,
	can_transition,
	check_transition,
	days_until,
	fees_rows,
	is_post_dated,
	reversal_rows,
	shares_total,
)


class TestStatusMachine(unittest.TestCase):
	def test_the_happy_path(self):
		self.assertTrue(can_transition(STATUS_RECEIVED, STATUS_UNDER_COLLECTION))
		self.assertTrue(can_transition(STATUS_UNDER_COLLECTION, STATUS_COLLECTED))
		self.assertTrue(can_transition(STATUS_COLLECTED, STATUS_RETURNED))

	def test_a_collected_cheque_does_not_go_back_to_under_collection(self):
		self.assertFalse(can_transition(STATUS_COLLECTED, STATUS_UNDER_COLLECTION))
		with self.assertRaises(CalcError):
			check_transition(STATUS_COLLECTED, STATUS_UNDER_COLLECTION)

	def test_a_returned_cheque_is_final(self):
		self.assertFalse(can_transition(STATUS_RETURNED, STATUS_COLLECTED))

	def test_the_same_status_twice_is_refused_with_a_clear_message(self):
		with self.assertRaises(CalcError) as raised:
			check_transition(STATUS_COLLECTED, STATUS_COLLECTED)
		self.assertIn("بالفعل", str(raised.exception))


class TestDates(unittest.TestCase):
	def test_a_later_due_date_is_post_dated(self):
		self.assertTrue(is_post_dated(date(2026, 1, 1), date(2026, 3, 1)))
		self.assertFalse(is_post_dated(date(2026, 1, 1), date(2026, 1, 1)))
		self.assertFalse(is_post_dated(date(2026, 1, 1), None))

	def test_days_until_counts_both_ways(self):
		self.assertEqual(days_until(date(2026, 1, 11), date(2026, 1, 1)), 10)
		self.assertEqual(days_until(date(2025, 12, 30), date(2026, 1, 1)), -2)


class TestAllocation(unittest.TestCase):
	def test_the_parts_add_up_to_the_total(self):
		rows = allocate(1000, [{"partner": "A", "percentage": 33.33}, {"partner": "B", "percentage": 66.67}])
		self.assertEqual(shares_total(rows), 1000.0)

	def test_the_odd_cent_goes_to_the_largest_share(self):
		rows = allocate(100, [{"partner": "A", "percentage": 33.33}, {"partner": "B", "percentage": 66.67}])
		self.assertEqual(shares_total(rows), 100.0)
		self.assertEqual(rows[0]["share_amount"], 33.33)
		self.assertEqual(rows[1]["share_amount"], 66.67)

	def test_a_split_that_does_not_add_up_is_refused(self):
		with self.assertRaises(CalcError) as raised:
			allocate(1000, [{"partner": "A", "percentage": 40}, {"partner": "B", "percentage": 40}])
		self.assertIn("100", str(raised.exception))

	def test_nothing_to_split_is_refused(self):
		with self.assertRaises(CalcError):
			allocate(0, [{"partner": "A", "percentage": 100}])
		with self.assertRaises(CalcError):
			allocate(100, [])

	def test_a_hundred_percent_partner_takes_everything(self):
		rows = allocate(5000.55, [{"partner": "A", "percentage": 100}])
		self.assertEqual(rows[0]["share_amount"], 5000.55)


class TestBalance(unittest.TestCase):
	def test_a_balanced_entry_passes(self):
		rows = [
			{"account": "Debtors", "debit_in_account_currency": 500},
			{"account": "Bank", "credit_in_account_currency": 500},
		]
		self.assertEqual(assert_balanced(rows), {"debit": 500.0, "credit": 500.0})

	def test_an_unbalanced_entry_is_refused(self):
		rows = [
			{"account": "Debtors", "debit_in_account_currency": 500},
			{"account": "Bank", "credit_in_account_currency": 400},
		]
		with self.assertRaises(CalcError) as raised:
			assert_balanced(rows)
		self.assertIn("متوازن", str(raised.exception))

	def test_an_empty_entry_is_refused(self):
		with self.assertRaises(CalcError):
			assert_balanced([])

	def test_a_row_with_no_account_is_refused(self):
		rows = [
			{"debit_in_account_currency": 500},
			{"account": "Bank", "credit_in_account_currency": 500},
		]
		with self.assertRaises(CalcError):
			assert_balanced(rows)

	def test_a_row_with_debit_and_credit_is_refused(self):
		rows = [
			{"account": "Debtors", "debit_in_account_currency": 500, "credit_in_account_currency": 500},
		]
		with self.assertRaises(CalcError):
			assert_balanced(rows)

	def test_an_entry_with_only_one_side_is_refused(self):
		rows = [{"account": "Debtors", "debit_in_account_currency": 500}]
		with self.assertRaises(CalcError):
			assert_balanced(rows)


class TestReversal(unittest.TestCase):
	def test_debit_and_credit_swap_and_the_party_is_kept(self):
		gl_rows = [
			{"account": "Debtors", "party_type": "Customer", "party": "CUST-1", "debit": 700, "credit": 0},
			{"account": "Bank", "party_type": None, "party": None, "debit": 0, "credit": 700},
		]
		rows = reversal_rows(gl_rows)
		self.assertEqual(rows[0]["credit_in_account_currency"], 700.0)
		self.assertEqual(rows[0]["debit_in_account_currency"], 0.0)
		self.assertEqual(rows[0]["party"], "CUST-1")
		self.assertEqual(rows[1]["debit_in_account_currency"], 700.0)
		assert_balanced(rows)

	def test_an_empty_ledger_row_is_dropped(self):
		self.assertEqual(reversal_rows([{"account": "Bank", "debit": 0, "credit": 0}]), [])


class TestFees(unittest.TestCase):
	def test_fees_are_an_expense_out_of_the_bank(self):
		rows = fees_rows(150, "Bank Charges", "Bank")
		self.assertEqual(rows[0], {"account": "Bank Charges", "debit_in_account_currency": 150.0})
		self.assertEqual(rows[1], {"account": "Bank", "credit_in_account_currency": 150.0})
		assert_balanced(rows)

	def test_no_fees_means_no_entry(self):
		self.assertEqual(fees_rows(0, "Bank Charges", "Bank"), [])

	def test_fees_without_an_account_are_refused(self):
		with self.assertRaises(CalcError):
			fees_rows(150, "", "Bank")

	def test_fees_out_of_the_expense_account_itself_are_refused(self):
		with self.assertRaises(CalcError):
			fees_rows(150, "Bank", "Bank")


if __name__ == "__main__":
	unittest.main()
