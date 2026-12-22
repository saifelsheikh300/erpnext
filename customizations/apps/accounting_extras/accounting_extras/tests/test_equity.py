"""Partners and profit distribution on a site.

Run them on a site that has ERPNext:

    bench --site site1.local run-tests --app accounting_extras

Each test is rolled back by FrappeTestCase, so nothing is left on the site.
"""

import frappe
from frappe.tests.utils import FrappeTestCase
from frappe.utils import add_days, flt, nowdate

from accounting_extras.equity.report.partner_equity.partner_equity import execute as equity_report
from accounting_extras.tests.fixtures import ensure_settings, ledger_totals, prepare_company


class EquityTestCase(FrappeTestCase):
	def setUp(self):
		self.context = prepare_company()
		if not self.context or self.context.get("missing"):
			self.skipTest("no company with receivable/payable/bank/expense/equity accounts on this site")
		ensure_settings(self.context)

	def tearDown(self):
		frappe.set_user("Administrator")

	def make_partner(self, name, percentage, active=1):
		partner = frappe.new_doc("Partner")
		partner.partner_name = name
		partner.company = self.context["company"]
		partner.ownership_percentage = percentage
		partner.active = active
		partner.capital_account = self.context["accounts"]["equity"]
		partner.flags.ignore_permissions = True
		partner.insert()
		return partner

	def make_distribution(self, net_profit=1000, distributed=None, from_days_ago=90, to_days_ago=30):
		doc = frappe.new_doc("Profit Distribution")
		doc.company = self.context["company"]
		doc.profit_source = "Manual"
		doc.net_profit = flt(net_profit)
		doc.distributed_amount = flt(net_profit if distributed is None else distributed)
		doc.from_date = add_days(nowdate(), -from_days_ago)
		doc.to_date = add_days(nowdate(), -to_days_ago)
		doc.distribution_date = nowdate()
		doc.flags.ignore_permissions = True
		doc.insert()
		return doc


class TestPartner(EquityTestCase):
	def test_partners_cannot_own_more_than_the_company(self):
		self.make_partner("_AE Partner A", 60)
		with self.assertRaises(frappe.ValidationError):
			self.make_partner("_AE Partner B", 60)

	def test_a_percentage_of_zero_is_refused(self):
		with self.assertRaises(frappe.ValidationError):
			self.make_partner("_AE Partner Zero", 0)


class TestDistribution(EquityTestCase):
	def test_the_split_is_by_ownership_and_the_entry_balances(self):
		self.make_partner("_AE Partner A", 60)
		self.make_partner("_AE Partner B", 40)
		doc = self.make_distribution(net_profit=1000)
		doc.submit()

		self.assertEqual(len(doc.partners), 2)
		self.assertEqual(flt(doc.total_share), 1000)
		shares = {row.partner: flt(row.share_amount) for row in doc.partners}
		self.assertEqual(sorted(shares.values()), [400.0, 600.0])

		entry = frappe.get_doc("Journal Entry", doc.journal_entry)
		self.assertEqual(entry.docstatus, 1)
		totals = ledger_totals("Journal Entry", entry.name)
		self.assertEqual(totals["debit"], 1000)
		self.assertEqual(totals["credit"], 1000)

	def test_a_split_that_does_not_add_up_is_refused(self):
		self.make_partner("_AE Partner A", 50)
		with self.assertRaises(frappe.ValidationError):
			self.make_distribution(net_profit=1000).submit()

	def test_distributing_more_than_the_profit_is_refused(self):
		self.make_partner("_AE Partner A", 100)
		with self.assertRaises(frappe.ValidationError):
			self.make_distribution(net_profit=1000, distributed=1500)

	def test_the_same_period_twice_is_refused(self):
		self.make_partner("_AE Partner A", 100)
		self.make_distribution(net_profit=1000).submit()
		with self.assertRaises(frappe.ValidationError):
			self.make_distribution(net_profit=1000).submit()

	def test_a_part_of_the_profit_can_be_kept_in_the_company(self):
		self.make_partner("_AE Partner A", 100)
		doc = self.make_distribution(net_profit=1000, distributed=600)
		doc.submit()
		self.assertEqual(flt(doc.undistributed_amount), 400)
		self.assertEqual(flt(doc.total_share), 600)
		self.assertEqual(ledger_totals("Journal Entry", doc.journal_entry)["debit"], 600)

	def test_cancelling_the_distribution_cancels_its_entry(self):
		self.make_partner("_AE Partner A", 100)
		doc = self.make_distribution(net_profit=1000)
		doc.submit()
		entry_name = doc.journal_entry
		doc.cancel()
		self.assertEqual(frappe.db.get_value("Journal Entry", entry_name, "docstatus"), 2)


class TestEquityReport(EquityTestCase):
	def test_every_partner_of_the_company_is_listed(self):
		self.make_partner("_AE Partner A", 70)
		self.make_partner("_AE Partner B", 30)
		columns, data = equity_report({"company": self.context["company"], "as_of_date": nowdate()})
		names = [row["partner_name"] for row in data]
		self.assertIn("_AE Partner A", names)
		self.assertIn("_AE Partner B", names)
		self.assertEqual(len(columns), 11)
