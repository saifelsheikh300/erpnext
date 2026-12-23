import frappe

CUSTOM_FIELDS = {
	"Item": [
		{
			"fieldname": "custom_eo_sku",
			"label": "EasyOrders SKU",
			"fieldtype": "Data",
			"insert_after": "item_name",
			"no_copy": 1,
			"search_index": 1,
			"in_standard_filter": 1,
		},
		{
			"fieldname": "custom_eo_product_taager_code",
			"label": "EasyOrders Product Taager Code",
			"fieldtype": "Data",
			"insert_after": "custom_eo_sku",
			"no_copy": 1,
		},
		{
			"fieldname": "custom_eo_variant_taager_code",
			"label": "EasyOrders Variant Taager Code",
			"fieldtype": "Data",
			"insert_after": "custom_eo_product_taager_code",
			"no_copy": 1,
		},
	],
	"Sales Order": [
		{
			"fieldname": "custom_eo_order_id",
			"label": "EasyOrders Order ID",
			"fieldtype": "Data",
			"insert_after": "po_no",
			"read_only": 1,
			"no_copy": 1,
			"search_index": 1,
			"print_hide": 1,
		},
		{
			"fieldname": "custom_eo_status",
			"label": "EasyOrders Status",
			"fieldtype": "Data",
			"insert_after": "custom_eo_order_id",
			"read_only": 1,
			"no_copy": 1,
			"in_standard_filter": 1,
		},
	],
	"Sales Invoice": [
		{
			"fieldname": "custom_eo_order_id",
			"label": "EasyOrders Order ID",
			"fieldtype": "Data",
			"insert_after": "po_no",
			"read_only": 1,
			"no_copy": 1,
			"search_index": 1,
			"print_hide": 1,
		},
		{
			"fieldname": "custom_eo_status",
			"label": "EasyOrders Status",
			"fieldtype": "Data",
			"insert_after": "custom_eo_order_id",
			"read_only": 1,
			"no_copy": 1,
		},
	],
	"Delivery Note": [
		{
			"fieldname": "custom_eo_order_id",
			"label": "EasyOrders Order ID",
			"fieldtype": "Data",
			"insert_after": "po_no",
			"read_only": 1,
			"no_copy": 1,
			"search_index": 1,
			"print_hide": 1,
		},
		{
			"fieldname": "custom_eo_status",
			"label": "EasyOrders Status",
			"fieldtype": "Data",
			"insert_after": "custom_eo_order_id",
			"read_only": 1,
			"no_copy": 1,
		},
	],
}


def after_install():
	make_custom_fields()


def after_migrate():
	# `install-app` on an already-installed app does not run after_install, and
	# custom fields can go missing after a site restore. migrate is the reliable hook.
	make_custom_fields()


def make_custom_fields():
	from frappe.custom.doctype.custom_field.custom_field import create_custom_field

	for doctype, fields in CUSTOM_FIELDS.items():
		for df in fields:
			if frappe.db.exists("Custom Field", {"dt": doctype, "fieldname": df["fieldname"]}):
				continue
			create_custom_field(doctype, df, ignore_validate=True)
