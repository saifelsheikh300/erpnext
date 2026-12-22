frappe.query_reports["Partner Equity"] = {
	filters: [
		{
			fieldname: "company",
			label: __("الشركة"),
			fieldtype: "Link",
			options: "Company",
			reqd: 1,
			default: frappe.defaults.get_user_default("Company"),
		},
		{
			fieldname: "as_of_date",
			label: __("حتى تاريخ"),
			fieldtype: "Date",
			default: frappe.datetime.get_today(),
		},
	],
};
