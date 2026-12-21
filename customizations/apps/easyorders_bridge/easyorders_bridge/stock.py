"""Push ERPNext stock to EasyOrders.

EasyOrders only takes a `delta`, so the push reads the product's current
quantity from the API, works out the difference and sends that. Keeping no
local "last pushed" number means a missed push corrects itself on the next run.
Docs: https://developers-docs.easyorders.ai/api-reference/products/adjust-stock.md
"""

import frappe
from frappe.utils import cint, flt, now_datetime

from easyorders_bridge import client
from easyorders_bridge.utils import (
	EasyOrdersError,
	ITEM_MAP_DOCTYPE,
	get_settings,
	log,
)

DIRTY_SET = "easyorders:dirty_items"


def on_stock_ledger_entry(doc, method=None):
	"""A stock movement marks its item; the scheduler pushes it."""
	settings = get_settings()
	if not (settings.enabled and settings.push_stock):
		return
	if not doc.get("item_code"):
		return
	if settings.warehouse and doc.get("warehouse") != settings.warehouse:
		return
	frappe.cache().sadd(DIRTY_SET, doc.item_code)


def erp_quantity(item_code, warehouse):
	return flt(frappe.db.get_value("Bin", {"item_code": item_code, "warehouse": warehouse}, "actual_qty"))


def resolve_item_map(item_code):
	"""The EasyOrders product (and variant) for this item, by SKU the first time."""
	mapping = frappe.db.get_value(
		ITEM_MAP_DOCTYPE,
		item_code,
		["easyorders_product_id", "easyorders_variant_id", "pending_idempotency_key"],
		as_dict=True,
	)
	if mapping and mapping.easyorders_product_id:
		return mapping

	product = client.find_product_by_sku(item_code)
	if not product:
		raise EasyOrdersError(
			"مفيش منتج في EasyOrders بالـ SKU «{}». اعمله من صفحة EasyOrders Item Map الأول.".format(item_code)
		)
	doc = frappe.new_doc(ITEM_MAP_DOCTYPE)
	doc.item_code = item_code
	doc.easyorders_product_id = product.get("id")
	doc.easyorders_sku = product.get("sku")
	doc.flags.ignore_permissions = True
	doc.insert()
	return frappe.db.get_value(
		ITEM_MAP_DOCTYPE,
		item_code,
		["easyorders_product_id", "easyorders_variant_id", "pending_idempotency_key"],
		as_dict=True,
	)


def current_quantity(product, variant_id=None):
	if variant_id:
		for variant in product.get("variants") or []:
			if variant.get("id") == variant_id:
				return cint(variant.get("quantity"))
		raise EasyOrdersError("النسخة {} مش موجودة في منتج EasyOrders ده.".format(variant_id))
	return cint(product.get("quantity"))


def push_item_stock(item_code, force=False):
	settings = get_settings()
	if not settings.enabled or not settings.push_stock:
		return None
	if not settings.warehouse:
		raise EasyOrdersError("اختار المخزن اللي بنقرأ منه المخزون في إعدادات EasyOrders.")

	item = frappe.get_cached_doc("Item", item_code)
	if item.get("disabled") or not item.get("is_stock_item"):
		return None

	target = cint(erp_quantity(item_code, settings.warehouse))
	mapping = resolve_item_map(item_code)
	product = client.get_product(mapping.easyorders_product_id)
	current = current_quantity(product, mapping.easyorders_variant_id)
	delta = target - current

	if delta == 0:
		frappe.db.set_value(
			ITEM_MAP_DOCTYPE,
			item_code,
			{"last_pushed_qty": target, "last_push_at": now_datetime()},
			update_modified=False,
		)
		return None

	# A key kept on the row, so a retry after a network error replays the first
	# answer instead of adjusting the stock twice.
	key = mapping.pending_idempotency_key or "erp-{}-{}-{}".format(
		item_code, target, frappe.generate_hash(length=8)
	)
	frappe.db.set_value(
		ITEM_MAP_DOCTYPE, item_code, "pending_idempotency_key", key, update_modified=False
	)
	try:
		client.adjust_stock(
			mapping.easyorders_product_id,
			delta,
			variant_id=mapping.easyorders_variant_id,
			idempotency_key=key,
		)
	except Exception as exc:
		frappe.db.set_value(
			ITEM_MAP_DOCTYPE, item_code, "last_error", str(exc)[:500], update_modified=False
		)
		raise

	frappe.db.set_value(
		ITEM_MAP_DOCTYPE,
		item_code,
		{
			"pending_idempotency_key": "",
			"last_pushed_qty": target,
			"last_push_at": now_datetime(),
			"last_error": "",
		},
		update_modified=False,
	)
	log(
		"Outbound",
		"stock_push",
		message="{}: {} → {} (delta {})".format(item_code, current, target, delta),
		reference_doctype="Item",
		reference_name=item_code,
		idempotency_key=key,
	)
	return target
