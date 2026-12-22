"""Shared helpers: doctype names, shipping cost math and custody quantities.

The functions that do arithmetic take plain numbers and return plain numbers,
so the tests can check the math without a site.
"""

import frappe
from frappe.utils import flt

SETTINGS_DOCTYPE = "Shipping Settings"
COMPANY_DOCTYPE = "Shipping Company"
SHIPMENT_DOCTYPE = "Shipment"
SETTLEMENT_DOCTYPE = "Shipping Settlement"
CUSTODY_DOCTYPE = "Rep Custody"

# How a shipping company charges for one shipment.
METHOD_FLAT = "Flat per shipment"
METHOD_WEIGHT = "By weight"
METHOD_PERCENT = "Percent of invoice value"
METHOD_MANUAL = "Manual"

# Where a shipment stands.
STATUS_IN_TRANSIT = "In transit"
STATUS_DELIVERED = "Delivered"
STATUS_RETURNED = "Returned"
STATUS_CANCELLED = "Cancelled"
STATUSES = (STATUS_IN_TRANSIT, STATUS_DELIVERED, STATUS_RETURNED, STATUS_CANCELLED)

# The sales documents a shipment can carry. Their stock movement is what the
# custody settlement counts as sold.
SALES_DOCTYPES = ("Sales Invoice", "Delivery Note")


class CustodyError(frappe.ValidationError):
	"""A custody problem we can explain to the user."""


def get_settings():
	return frappe.get_cached_doc(SETTINGS_DOCTYPE)


def money(value):
	return flt(value, 2)


def shipping_cost(method, rate, weight=0, invoice_value=0, manual=0):
	"""What one shipment costs, the way its company charges for it."""
	rate = flt(rate)
	if method == METHOD_FLAT:
		return money(rate)
	if method == METHOD_WEIGHT:
		return money(rate * flt(weight))
	if method == METHOD_PERCENT:
		return money(flt(invoice_value) * rate / 100.0)
	return money(manual)


def settlement_total(rows):
	"""The sum of the shipment costs one settlement covers."""
	return money(sum(flt(row.get("cost")) for row in rows))


def custody_state(loaded, sold, returned, actual=None):
	"""Loaded minus sold minus returned, and how that compares with the shelf.

	`actual` is what the custody warehouse really holds for the item. When it is
	None the shelf was not counted, so shortage and overage stay zero.
	"""
	loaded, sold, returned = flt(loaded), flt(sold), flt(returned)
	expected = loaded - sold - returned
	if actual is None:
		return {"expected": money(expected), "shortage": 0.0, "overage": 0.0}
	difference = flt(actual) - expected
	return {
		"expected": money(expected),
		"shortage": money(-difference) if difference < 0 else 0.0,
		"overage": money(difference) if difference > 0 else 0.0,
	}


def returned_fits(loaded, sold, returned):
	"""A rep cannot bring back more than was loaded and not sold."""
	return flt(returned) + flt(sold) <= flt(loaded) + 1e-9
