"""أرصدة الشيكات حسب الحالة والتاريخ.

Every cheque of the company whose own date falls inside the period, counted and
summed by status and direction: how much is still on paper, how much was
collected, and how much came back.
"""

import frappe
from frappe.utils import getdate, nowdate

from accounting_extras.calc import direction_label, status_label


def execute(filters=None):
	filters = frappe._dict(filters or {})
	if not filters.company:
		frappe.throw("اختار الشركة الأول.")

	from_date = getdate(filters.from_date) if filters.from_date else getdate(nowdate()).replace(day=1)
	to_date = getdate(filters.to_date) if filters.to_date else getdate(nowdate())

	rows = frappe.db.sql(
		"""
		select status, direction, count(*) as cheques, sum(amount) as amount
		from `tabCheque`
		where docstatus = 1
			and company = %(company)s
			and cheque_date between %(from_date)s and %(to_date)s
		group by status, direction
		order by status asc, direction asc
		""",
		{"company": filters.company, "from_date": from_date, "to_date": to_date},
		as_dict=True,
	)

	data = []
	for row in rows:
		data.append(
			{
				"status": row.status,
				"status_label": status_label(row.status),
				"direction": row.direction,
				"direction_label": direction_label(row.direction),
				"cheques": row.cheques,
				"amount": row.amount,
			}
		)

	columns = [
		{"label": "الحالة", "fieldname": "status_label", "fieldtype": "Data", "width": 140},
		{"label": "النوع", "fieldname": "direction_label", "fieldtype": "Data", "width": 160},
		{"label": "عدد الشيكات", "fieldname": "cheques", "fieldtype": "Int", "width": 110},
		{"label": "الإجمالي", "fieldname": "amount", "fieldtype": "Currency", "width": 150},
	]
	return columns, data
