"""Guards on the documents this app posts to."""

import frappe

from accounting_extras.calc import status_label
from accounting_extras.utils import AccountingExtrasError


def on_payment_entry_cancel(doc, method=None):
	"""A Payment Entry a cheque posted must not be cancelled from under the cheque.

	Cancelling it would leave the cheque pointing at a cancelled entry: the
	collection disappears from the books and nothing says so. The cheque is the
	place to undo a collection, because it also handles the bounce fees.
	"""
	cheque = frappe.db.get_value(
		"Cheque",
		{"payment_entry": doc.name, "docstatus": 1},
		["name", "status"],
		as_dict=True,
	)
	if not cheque:
		return
	raise AccountingExtrasError(
		"الدفعة «{}» جاية من الشيك «{}» (حالته: {}). سيبها زي ما هي — لو الشيك ارتجع، "
		"سجّل «مرتجع» على الشيك وهو اللي هيعمل القيد العكسي والرسوم.".format(
			doc.name, cheque.name, status_label(cheque.status)
		)
	)
