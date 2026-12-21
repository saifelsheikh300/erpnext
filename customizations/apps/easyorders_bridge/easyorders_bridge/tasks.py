"""Scheduled work: the stock push and the daily token check."""

import frappe
from frappe.utils import cint

from easyorders_bridge import client, stock
from easyorders_bridge.utils import get_settings, log


def push_dirty_stock():
	"""Push every item that moved since the last run, oldest first."""
	settings = get_settings()
	if not (settings.enabled and settings.push_stock):
		return 0
	cache = frappe.cache()
	dirty = sorted(cache.smembers(stock.DIRTY_SET) or [])
	if dirty and isinstance(dirty[0], bytes):
		dirty = [item.decode() for item in dirty]
	limit = cint(settings.max_items_per_run) or 100
	pushed = 0
	for item_code in dirty[:limit]:
		try:
			stock.push_item_stock(item_code)
			cache.srem(stock.DIRTY_SET, item_code)
			pushed += 1
			frappe.db.commit()
		except Exception as exc:
			frappe.db.rollback()
			log(
				"Outbound",
				"stock_push_failed",
				reference_doctype="Item",
				reference_name=item_code,
				error=str(exc),
				message="المخزون ما اتدفعش، هيحاول تاني في الدورة الجاية.",
			)
			frappe.db.commit()
	return pushed


def daily_housekeeping():
	settings = get_settings()
	if not settings.enabled:
		return
	if settings.token_expires_at and client.token_is_expiring(settings, margin_minutes=24 * 60):
		client.refresh_access_token(settings)
	frappe.db.commit()
