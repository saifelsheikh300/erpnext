frappe.query_reports["Cheques Due Soon"] = {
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
			fieldname: "within_days",
			label: __("خلال عدد أيام"),
			fieldtype: "Int",
			default: 30,
		},
		{
			fieldname: "direction",
			label: __("النوع"),
			fieldtype: "Select",
			options: ["", "Incoming", "Outgoing"],
		},
		{
			fieldname: "include_overdue",
			label: __("اشمل المتأخر"),
			fieldtype: "Check",
			default: 1,
		},
	],
};
