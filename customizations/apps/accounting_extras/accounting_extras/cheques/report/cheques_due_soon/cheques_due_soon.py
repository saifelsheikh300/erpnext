"""الشيكات المستحقة قريبًا: كل شيك لسه ما اتحصّلش وتاريخ استحقاقه قريب.

The point of the report is the post-dated cheque: it exists on paper, it is not
in the bank yet, and somebody has to remember to deposit it. A cheque whose due
date is later than its own date shows as post-dated; one whose due date has
already passed shows with a negative days-left so it stands out.
"""

import frappe
from frappe.utils import cint, getdate, nowdate

from accounting_extras.calc import (
	STATUS_RECEIVED,
	STATUS_UNDER_COLLECTION,
	direction_label,
	days_until,
	is_post_dated,
	status_label,
)

OPEN_STATUSES = (STATUS_RECEIVED, STATUS_UNDER_COLLECTION)


def execute(filters=None):
	filters = frappe._dict(filters or {})
	if not filters.company:
		frappe.throw("اختار الشركة الأول.")

	days = cint(filters.within_days) or 30
	today = getdate(nowdate())
	conditions = [
		"c.docstatus = 1",
		"c.company = %(company)s",
		"c.status in %(statuses)s",
		"c.due_date <= date_add(%(today)s, interval %(days)s day)",
	]
	params = {
		"company": filters.company,
		"statuses": OPEN_STATUSES,
		"today": today,
		"days": days,
	}
	if filters.direction:
		conditions.append("c.direction = %(direction)s")
		params["direction"] = filters.direction
	if not cint(filters.include_overdue):
		conditions.append("c.due_date >= %(today)s")

	rows = frappe.db.sql(
		"""
		select c.name, c.cheque_no, c.direction, c.party_type, c.party, c.bank_name,
			c.cheque_date, c.due_date, c.amount, c.status
		from `tabCheque` c
		where {conditions}
		order by c.due_date asc, c.name asc
		""".format(conditions=" and ".join(conditions)),
		params,
		as_dict=True,
	)

	data = []
	for row in rows:
		data.append(
			{
				"name": row.name,
				"cheque_no": row.cheque_no,
				"direction": row.direction,
				"direction_label": direction_label(row.direction),
				"party_type": row.party_type,
				"party": row.party,
				"bank_name": row.bank_name,
				"cheque_date": row.cheque_date,
				"due_date": row.due_date,
				"days_left": days_until(getdate(row.due_date), today),
				"is_post_dated": 1 if is_post_dated(getdate(row.cheque_date), getdate(row.due_date)) else 0,
				"amount": row.amount,
				"status": row.status,
				"status_label": status_label(row.status),
			}
		)

	columns = [
		{"label": "الشيك", "fieldname": "name", "fieldtype": "Link", "options": "Cheque", "width": 150},
		{"label": "رقم الشيك", "fieldname": "cheque_no", "fieldtype": "Data", "width": 130},
		{"label": "النوع", "fieldname": "direction_label", "fieldtype": "Data", "width": 120},
		{"label": "الطرف", "fieldname": "party", "fieldtype": "Dynamic Link", "options": "party_type", "width": 160},
		{"label": "البنك", "fieldname": "bank_name", "fieldtype": "Data", "width": 120},
		{"label": "تاريخ الشيك", "fieldname": "cheque_date", "fieldtype": "Date", "width": 100},
		{"label": "تاريخ الاستحقاق", "fieldname": "due_date", "fieldtype": "Date", "width": 110},
		{"label": "باقي أيام", "fieldname": "days_left", "fieldtype": "Int", "width": 90},
		{"label": "مؤجل", "fieldname": "is_post_dated", "fieldtype": "Check", "width": 70},
		{"label": "المبلغ", "fieldname": "amount", "fieldtype": "Currency", "width": 130},
		{"label": "الحالة", "fieldname": "status_label", "fieldtype": "Data", "width": 110},
	]
	return columns, data
