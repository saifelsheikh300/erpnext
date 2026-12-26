"""Turn an EasyOrders `orders` webhook into a Sales Order."""

import frappe
from frappe import _
from frappe.utils import add_days, cint, flt, get_datetime, getdate, now_datetime

from eo_bridge.utils import (
	as_float,
	get_settings,
	money_equal,
	normalize_phone,
	quarantine,
)


def handle_order_created(event, payload):
	settings = get_settings()

	eo_order_id = payload.get("id")
	if not eo_order_id:
		return quarantine(event, "missing_id")

	store_id = payload.get("store_id")
	if settings.eo_store_id and store_id and store_id != settings.eo_store_id:
		return quarantine(event, "wrong_store")

	existing = frappe.db.get_value("EO Order Link", {"eo_order_id": eo_order_id}, "name")
	if existing:
		return {"state": "duplicate", "linked_doctype": "EO Order Link", "linked_name": existing}

	customer, phone, error = _resolve_customer(payload, settings)
	if error:
		return quarantine(event, error)

	items, error = _build_items(payload, settings)
	if error:
		return quarantine(event, error)

	error = _check_totals(payload, items, settings)
	if error:
		return quarantine(event, error)

	status = payload.get("status") or "pending"
	delivery_date = _delivery_date(payload, settings)

	sales_order = _create_sales_order(payload, settings, customer, items, delivery_date, status)

	link = frappe.new_doc("EO Order Link")
	link.eo_order_id = eo_order_id
	link.status = status
	link.customer = customer
	link.customer_phone = phone
	link.total_cost = as_float(payload.get("total_cost"))
	link.shipping_cost = as_float(payload.get("shipping_cost"))
	link.payment_method = payload.get("payment_method")
	link.sales_order = sales_order.name
	link.last_event_at = now_datetime()
	link.last_synced_at = now_datetime()
	if settings.order_submit_mode != "auto":
		link.needs_review = 1
		link.review_reason = "submit_pending"
	link.flags.ignore_permissions = True
	link.insert()

	# The comment is documentation only: never let it fail the order.
	try:
		sales_order.add_comment(
			"Comment",
			f"تم الإنشاء من إيزي أوردرز (طلب {eo_order_id}). الحالة: {status}",
		)
	except Exception:
		frappe.log_error(title="EO Bridge: could not comment on Sales Order", message=frappe.get_traceback())

	return {"state": "processed", "linked_doctype": "Sales Order", "linked_name": sales_order.name}


def _delivery_date(payload, settings):
	"""Returns a plain date.

	EasyOrders timestamps carry an offset (+02:00). A tz-aware datetime written
	into a Date column is rejected by MariaDB, so the value is reduced to its
	date part in the store's own offset before it reaches ERPNext.
	"""
	base = None
	for field in ("created_at", "updated_at"):
		value = payload.get(field)
		if value:
			try:
				base = get_datetime(value)
				break
			except Exception:
				continue
	return getdate(add_days(base or now_datetime(), cint(settings.delivery_lead_days or 0)))


def _resolve_customer(payload, settings):
	phone = normalize_phone(payload.get("phone"))
	if not phone:
		return None, None, "bad_phone"

	existing = _find_customer(phone)
	if existing:
		return existing, phone, None

	if not settings.auto_customer:
		return None, phone, "customer_missing"

	full_name = (payload.get("full_name") or "").strip() or f"عميل إيزي أوردرز - {phone[-4:]}"

	customer = frappe.new_doc("Customer")
	customer.customer_name = full_name
	customer.customer_type = "Individual"
	customer.customer_group = _customer_group(settings)
	customer.territory = _territory(settings)
	if frappe.get_meta("Customer").has_field("mobile_no"):
		customer.mobile_no = phone
	customer.flags.ignore_permissions = True
	customer.insert()

	_create_address(customer.name, payload, phone)
	return customer.name, phone, None


def _selling_price_list(settings):
	"""Settings value, then the ERPNext selling default, then the first selling price list.

	A Sales Order without a selling price list fails as mandatory on a fresh site,
	taking selling_price_list, price_list_currency and plc_conversion_rate with it.
	"""
	configured = settings.get("selling_price_list") if hasattr(settings, "get") else None
	if configured:
		return configured

	value = frappe.db.get_single_value("Selling Settings", "selling_price_list")
	if value and frappe.db.exists("Price List", value):
		return value

	rows = frappe.get_all(
		"Price List",
		filters={"selling": 1, "enabled": 1},
		pluck="name",
		limit=1,
		order_by="name asc",
	)
	return rows[0] if rows else None


def _customer_group(settings):
	"""Settings value, then the ERPNext selling default, then a real (non-group) node.

	A Customer without a customer group is rejected as mandatory on a site that was
	never configured through the setup wizard, and that used to fail the whole order.
	"""
	def _leaf(name):
		if not name:
			return None
		if frappe.db.get_value("Customer Group", name, "is_group"):
			return None
		return name

	configured = settings.get("customer_group") if hasattr(settings, "get") else None
	if _leaf(configured):
		return configured

	group = _leaf(frappe.db.get_single_value("Selling Settings", "customer_group"))
	if group:
		return group

	groups = frappe.get_all("Customer Group", filters={"is_group": 0}, limit=1, pluck="name")
	return groups[0] if groups else None


def _warehouse(settings):
	"""المستودع من الإعدادات، وإلا الافتراضي في Stock Settings، وإلا أول مستودع مش Transit."""
	configured = settings.get("warehouse") if hasattr(settings, "get") else None
	if configured and frappe.db.exists("Warehouse", configured):
		return configured

	wh = frappe.db.get_single_value("Stock Settings", "default_warehouse")
	if wh and frappe.db.exists("Warehouse", wh):
		return wh

	company = settings.get("company") if hasattr(settings, "get") else None
	if not company:
		company = frappe.defaults.get_global_default("company") or frappe.db.get_value("Company", {}, "name")
	filters = {"is_group": 0, "warehouse_type": ["!=", "Transit"]}
	if company:
		filters["company"] = company
	rows = frappe.get_all("Warehouse", filters=filters, limit=1, pluck="name")
	return rows[0] if rows else None


def _territory(settings):
	def _leaf(name):
		if not name:
			return None
		if frappe.db.get_value("Territory", name, "is_group"):
			return None
		return name

	configured = settings.get("territory_default") if hasattr(settings, "get") else None
	if _leaf(configured):
		return configured

	territory = _leaf(frappe.db.get_single_value("Selling Settings", "territory"))
	if territory:
		return territory

	territories = frappe.get_all("Territory", filters={"is_group": 0}, limit=1, pluck="name")
	return territories[0] if territories else None


def _find_customer(phone):
	if frappe.get_meta("Customer").has_field("mobile_no"):
		name = frappe.db.get_value("Customer", {"mobile_no": phone}, "name")
		if name:
			return name

	contact = frappe.db.get_value("Contact Phone", {"phone": phone}, "parent")
	if contact:
		linked = frappe.get_all(
			"Dynamic Link",
			filters={"parent": contact, "parenttype": "Contact", "link_doctype": "Customer"},
			pluck="link_name",
			limit=1,
		)
		if linked:
			return linked[0]
	return None


def _create_address(customer, payload, phone):
	address_text = (payload.get("address") or "").strip()
	government = (payload.get("government") or "").strip()
	if not address_text and not government:
		return

	address = frappe.new_doc("Address")
	address.address_title = customer
	address.address_type = "Shipping"
	address.address_line1 = address_text or government
	if government:
		address.city = government
	address.phone = phone
	address.append("links", {"link_doctype": "Customer", "link_name": customer})
	address.flags.ignore_permissions = True
	try:
		address.insert()
	except Exception:
		frappe.log_error(title="EO Bridge: could not create address", message=frappe.get_traceback())


def _build_items(payload, settings):
	items = []
	shipping = as_float(payload.get("shipping_cost"))

	for row in payload.get("cart_items") or []:
		quantity = as_float(row.get("quantity"))
		if quantity <= 0:
			return None, "bad_qty"

		item_code = _match_item(row)
		if not item_code:
			return None, "unmatched_item"

		_remember_mapping(item_code, row)

		items.append(
			{
				"item_code": item_code,
				"qty": quantity,
				"rate": as_float(row.get("price")),
				"warehouse": _warehouse(settings),
			}
		)

	if not items:
		return None, "empty_order"

	if shipping > 0:
		if not settings.shipping_item:
			return None, "shipping_item_missing"
		items.append(
			{
				"item_code": settings.shipping_item,
				"qty": 1,
				"rate": shipping,
				"warehouse": _warehouse(settings),
			}
		)

	return items, None


def _match_item(row):
	product = row.get("product") or {}
	variant = row.get("variant") or {}

	candidates = [
		variant.get("taager_code"),
		product.get("sku"),
		product.get("taager_code"),
	]
	for code in candidates:
		found = _find_item(code)
		if found:
			return found
	return None


def _remember_mapping(item_code, row):
	"""Store the EasyOrders codes on the item so the stock sync can push quantities later."""
	meta = frappe.get_meta("Item")
	if not meta.has_field("custom_eo_sku"):
		return

	product = row.get("product") or {}
	variant = row.get("variant") or {}

	updates = {}
	current = frappe.db.get_value(
		"Item",
		item_code,
		["custom_eo_sku", "custom_eo_product_taager_code", "custom_eo_variant_taager_code"],
		as_dict=True,
	) or frappe._dict()

	if product.get("sku") and not current.get("custom_eo_sku"):
		updates["custom_eo_sku"] = product.get("sku")
	if product.get("taager_code") and not current.get("custom_eo_product_taager_code"):
		updates["custom_eo_product_taager_code"] = product.get("taager_code")
	if variant.get("taager_code") and not current.get("custom_eo_variant_taager_code"):
		updates["custom_eo_variant_taager_code"] = variant.get("taager_code")

	if not updates:
		return
	frappe.db.set_value("Item", item_code, updates, update_modified=False)

	try:
		from eo_bridge.stock_sync import register_item

		register_item(item_code)
	except Exception:
		frappe.log_error(title="EO Bridge: could not register item for stock sync", message=frappe.get_traceback())


def _find_item(code):
	if not code:
		return None
	code = str(code).strip()
	if not code:
		return None

	if frappe.db.exists("Item", code):
		return code

	barcode_parent = frappe.db.get_value("Item Barcode", {"barcode": code}, "parent")
	if barcode_parent:
		return barcode_parent

	item_meta = frappe.get_meta("Item")
	for field in ("custom_eo_sku", "custom_eo_product_taager_code", "custom_eo_variant_taager_code"):
		if item_meta.has_field(field):
			name = frappe.db.get_value("Item", {field: code}, "name")
			if name:
				return name
	return None


def _check_totals(payload, items, settings):
	products_total = 0.0
	for row in items:
		if settings.shipping_item and row["item_code"] == settings.shipping_item:
			continue
		products_total += flt(row["rate"]) * flt(row["qty"])

	cost = as_float(payload.get("cost"))
	shipping = as_float(payload.get("shipping_cost"))
	total = as_float(payload.get("total_cost"))

	if not money_equal(products_total, cost):
		return "total_mismatch"
	if not money_equal(cost + shipping, total):
		return "total_mismatch"
	return None


def _create_sales_order(payload, settings, customer, items, delivery_date, status):
	sales_order = frappe.new_doc("Sales Order")
	sales_order.customer = customer
	sales_order.company = settings.company
	sales_order.delivery_date = delivery_date
	sales_order.po_no = payload.get("id")
	sales_order.set_warehouse = _warehouse(settings)

	price_list = _selling_price_list(settings)
	if not price_list:
		frappe.throw(
			_(
				"EO Bridge: مفيش Price List للبيع على السايت. اعمل واحدة (أو حددها في EO Bridge Settings) "
				"وبعدها أعد معالجة الحدث."
			)
		)
	sales_order.selling_price_list = price_list

	meta = frappe.get_meta("Sales Order")
	if meta.has_field("custom_eo_order_id"):
		sales_order.custom_eo_order_id = payload.get("id")
	if meta.has_field("custom_eo_status"):
		sales_order.custom_eo_status = status

	for row in items:
		sales_order.append(
			"items",
			{
				"item_code": row["item_code"],
				"qty": row["qty"],
				"rate": row["rate"],
				"warehouse": row["warehouse"],
				"delivery_date": delivery_date,
			},
		)

	sales_order.flags.ignore_permissions = True
	try:
		sales_order.insert()
	except frappe.MandatoryError as exc:
		frappe.throw(
			_(
				"EO Bridge: السايت ناقص إعداد مطلوب لإنشاء Sales Order ({0}). "
				"راجع Price List و Selling Settings و Company."
			).format(str(exc))
		)

	if settings.order_submit_mode == "auto":
		sales_order.submit()

	return sales_order
