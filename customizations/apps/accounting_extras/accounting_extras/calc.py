"""The rules that decide a number or a status, with no frappe import.

Everything that has to be right for the books lives here, so it can be checked
without a site: the status machine, the profit split, and the balance test every
journal entry goes through. `tests/test_calc.py` covers this file alone.
"""

from decimal import ROUND_HALF_UP, Decimal

CENT = Decimal("0.01")

# How the Cheque document stores its two directions and five statuses.
DIRECTION_INCOMING = "Incoming"
DIRECTION_OUTGOING = "Outgoing"

STATUS_RECEIVED = "Received"
STATUS_UNDER_COLLECTION = "Under Collection"
STATUS_COLLECTED = "Collected"
STATUS_RETURNED = "Returned"
STATUS_CANCELLED = "Cancelled"

STATUS_LABELS = {
	STATUS_RECEIVED: "مستلم",
	STATUS_UNDER_COLLECTION: "تحت التحصيل",
	STATUS_COLLECTED: "محصّل",
	STATUS_RETURNED: "مرتجع",
	STATUS_CANCELLED: "ملغي",
}

DIRECTION_LABELS = {
	DIRECTION_INCOMING: "وارد (من عميل)",
	DIRECTION_OUTGOING: "صادر (لمورد)",
}

# Which step is allowed from which status. A step that is not listed here is
# refused before anything is posted, so a second click cannot move the cheque
# twice and a collected cheque cannot go back to "under collection".
ALLOWED_TRANSITIONS = {
	STATUS_RECEIVED: (STATUS_UNDER_COLLECTION, STATUS_COLLECTED, STATUS_RETURNED),
	STATUS_UNDER_COLLECTION: (STATUS_COLLECTED, STATUS_RETURNED),
	STATUS_COLLECTED: (STATUS_RETURNED,),
	STATUS_RETURNED: (),
	STATUS_CANCELLED: (),
}

# The two accounts a step posts to must not be the same one: a journal entry
# that debits and credits one account balances but records nothing.
BALANCE_TOLERANCE = Decimal("0.005")


class CalcError(ValueError):
	"""A rule was broken. The message is the one the user reads, in Arabic."""


def money(value):
	"""A Decimal with two places, so 0.1 + 0.2 is 0.30 and not 0.30000000000004."""
	if value in (None, ""):
		value = 0
	return Decimal(str(value)).quantize(CENT, rounding=ROUND_HALF_UP)


def status_label(status):
	return STATUS_LABELS.get(status, status or "")


def direction_label(direction):
	return DIRECTION_LABELS.get(direction, direction or "")


def can_transition(current, new):
	return new in ALLOWED_TRANSITIONS.get(current, ())


def check_transition(current, new):
	"""Refuse a step the cheque is not allowed to take from where it is."""
	if current == new:
		raise CalcError("الشيك حالته «{}» بالفعل، مش محتاج خطوة تانية.".format(status_label(current)))
	if not can_transition(current, new):
		raise CalcError(
			"مينفعش الشيك يروح من «{}» لـ«{}».".format(status_label(current), status_label(new))
		)
	return True


def is_post_dated(cheque_date, due_date):
	"""A cheque whose due date is after its own date: it is cashed later."""
	if not cheque_date or not due_date:
		return False
	return due_date > cheque_date


def days_until(due_date, today):
	"""Days left until the due date. Negative when it is already late."""
	if not due_date:
		return 0
	return (due_date - today).days


def allocate(amount, partners):
	"""Split `amount` over partners by ownership percentage.

	`partners` is a list of {"partner": name, "percentage": 30.0}. The
	percentages must add up to 100, because the whole amount is distributed:
	anything else would debit the retained earnings for an amount the credits do
	not cover, and the entry would not balance.

	The odd cents go to the largest share, so the parts always add up to
	`amount` exactly and the journal entry balances against the total.
	"""
	total = money(amount)
	if total <= 0:
		raise CalcError("المبلغ الموزّع لازم يكون أكبر من صفر.")
	if not partners:
		raise CalcError("مفيش شركاء في التوزيع.")

	percentages = sum((Decimal(str(row.get("percentage") or 0)) for row in partners), Decimal("0"))
	if abs(percentages - Decimal("100")) > Decimal("0.01"):
		raise CalcError(
			"نسب الشركاء مجموعها {}% ولازم يكون 100% بالظبط.".format(percentages.normalize())
		)

	rows = []
	for row in partners:
		percentage = Decimal(str(row.get("percentage") or 0))
		rows.append(
			{
				"partner": row.get("partner"),
				"percentage": float(percentage),
				"share_amount": float((total * percentage / Decimal("100")).quantize(CENT, ROUND_HALF_UP)),
			}
		)

	difference = total - sum((money(row["share_amount"]) for row in rows), Decimal("0"))
	if difference:
		largest = max(rows, key=lambda row: row["share_amount"])
		largest["share_amount"] = float(money(largest["share_amount"]) + difference)
	return rows


def shares_total(rows):
	return float(sum((money(row.get("share_amount")) for row in rows), Decimal("0")))


def assert_balanced(rows, tolerance=BALANCE_TOLERANCE):
	"""Every journal entry passes through here before it is submitted.

	Returns the totals as floats so the caller can put them in the remark.
	Raises when a row has no account, when one row carries both a debit and a
	credit, or when the two sides do not agree.
	"""
	if not rows:
		raise CalcError("قيد من غير سطور — مفيش حاجة تترحّل.")

	debit = Decimal("0")
	credit = Decimal("0")
	for index, row in enumerate(rows, start=1):
		if not row.get("account"):
			raise CalcError("السطر {} في القيد من غير حساب.".format(index))
		row_debit = money(row.get("debit_in_account_currency"))
		row_credit = money(row.get("credit_in_account_currency"))
		if row_debit and row_credit:
			raise CalcError("السطر {} فيه مدين ودائن في نفس الوقت.".format(index))
		if not row_debit and not row_credit:
			raise CalcError("السطر {} من غير مبلغ.".format(index))
		debit += row_debit
		credit += row_credit

	if debit <= 0 or credit <= 0:
		raise CalcError("القيد لازم يكون فيه مدين ودائن بمبالغ أكبر من صفر.")
	if abs(debit - credit) > Decimal(str(tolerance)):
		raise CalcError(
			"القيد مش متوازن: مدين {} ودائن {}.".format(float(debit), float(credit))
		)
	return {"debit": float(debit), "credit": float(credit)}


def reversal_rows(gl_rows):
	"""Mirror a posted entry's GL rows with debit and credit swapped.

	Used when a cheque comes back: the reversal is built from the Payment Entry's
	own ledger rows, so it always undoes exactly what was posted, on the same
	accounts, with the same party, without guessing an account.
	"""
	rows = []
	for row in gl_rows:
		debit = money(row.get("debit"))
		credit = money(row.get("credit"))
		if not debit and not credit:
			continue
		rows.append(
			{
				"account": row.get("account"),
				"debit_in_account_currency": float(credit),
				"credit_in_account_currency": float(debit),
				"party_type": row.get("party_type") or None,
				"party": row.get("party") or None,
				"cost_center": row.get("cost_center") or None,
			}
		)
	return rows


def fees_rows(fees, expense_account, bank_account):
	"""The bounced-cheque fees: an expense, paid out of the same bank account."""
	amount = money(fees)
	if amount <= 0:
		return []
	if not expense_account or not bank_account:
		raise CalcError("رسوم الارتجاع محتاجة حساب مصروف وحساب بنكي في إعدادات الشركة.")
	if expense_account == bank_account:
		raise CalcError("حساب الرسوم وحساب البنك واحد — مش هيتسجل مصروف.")
	return [
		{"account": expense_account, "debit_in_account_currency": float(amount)},
		{"account": bank_account, "credit_in_account_currency": float(amount)},
	]
