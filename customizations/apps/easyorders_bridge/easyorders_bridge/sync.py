"""Turn an EasyOrders order into a sales document, and keep the money in step.

The webhook only names the order (`resource_id`); the order itself is read from
the Admin API, because the event carries what changed and not the resource.
Docs: https://developers-docs.easyorders.ai/developer-api/webhooks.md
"""

import frappe
from frappe.utils import add_days, flt, now_datetime, today
from frappe.utils.synchronization import file_lock

from easyorders_bridge import client
from easyorders_bridge.utils import (
	EasyOrdersError,
	ITEM_MAP_DOCTYPE,
	ORDER_MAP_DOCTYPE,
	get_settings,
	log,
	phone_tail,
)

# Statuses in which the order no longer holds stock, per the orders overview.
RELEASED_STATUSES = {
	"canceled",
	"returned",
	"returning_from_delivery",
	"request_refund",
	"refund_in_progress",
	"refunded",
}


def handle_order(order_id, topic=None, force=False):
	"""Read the order and create (or update) the matching sales document."""
	settings = get_settings()
	if not settings.enabled:
		return None
	if not order_id:
		raise EasyOrdersError("الحدث جاي من غير order id، فمفيش حاجة نعملها.")

	with file_lock(lock_name="easyorders-order-{}".format(order_id), timeout=180):
		order = client.get_order(order_id)
		if not order:
			raise EasyOrdersError("EasyOrders رجّع طلب فاضي للـ id {}".format(order_id))

		mapping = frappe.db.get_value(
			ORDER_MAP_DOCTYPE,
			{"easyorders_order_id": order_id},
			["name", "document_type", "document_name", "status", "payment_status"],
			as_dict=True,
		)

		if mapping and mapping.document_name:
			update_mapping(mapping.name, order)
			document = frappe.get_doc(mapping.document_type, mapping.document_name)
			ensure_payment_entry(order, document)
			return mapping.document_name

		document = create_sales_document(order)
		return document.name


def create_sales_document(order):
	"""Create the Sales Order / Sales Invoice for this order. Safe to call twice."""
	settings = get_settings()
	if not settings.company:
		raise EasyOrdersError("اختار الشركة في إعدادات EasyOrders الأول.")
	if not settings.warehouse:
		raise EasyOrdersError("اختار المخزن الافتراضي في إعدادات EasyOrders الأول.")
	if not settings.currency:
		raise EasyOrdersError("اختار العملة في إعدادات EasyOrders الأول.")

	existing = frappe.db.get_value(
		ORDER_MAP_DOCTYPE,
		{"easyorders_order_id": order.get("id")},
		["document_type", "document_name"],
		as_dict=True,
	)
	if existing and existing.document_name:
		# The same order again: give back the document that is already there.
		return frappe.get_doc(existing.document_type, existing.document_name)

	mode = settings.mode or "Sales Order"
	document = frappe.new_doc(mode)
	document.company = settings.company
	document.customer = get_or_create_customer(order)
	document.transaction_date = today()
	if mode == "Sales Order":
		document.delivery_date = today()
	_set_if_present(document, "currency", settings.currency)
	_set_if_present(document, "selling_price_list", settings.price_list)
	_set_if_present(document, "ignore_pricing_rule", 1)
	_set_if_present(document, "po_no", "EO-{}".format(order.get("number") or ""))
	_set_if_present(
		document,
		"remarks",
		"EasyOrders #{} — {}".format(order.get("number") or "", order.get("id") or ""),
	)

	item_cache = {}
	for line in order.get("items") or []:
		item_code = resolve_item_code(line, item_cache)
		row = {
			"item_code": item_code,
			"qty": flt(line.get("quantity")) or 1,
			"rate": flt(line.get("price")),
			"warehouse": settings.warehouse,
		}
		if mode == "Sales Order":
			row["delivery_date"] = today()
		document.append("items", row)

	shipping = flt(order.get("shipping_cost"))
	if shipping:
		if not settings.shipping_account:
			raise EasyOrdersError(
				"الطلب فيه شحن ({}) ومفيش حساب شحن متحدد في الإعدادات.".format(shipping)
			)
		document.append(
			"taxes",
			{
				"charge_type": "Actual",
				"account_head": settings.shipping_account,
				"description": "Shipping — EasyOrders",
				"tax_amount": shipping,
			},
		)

	discount = flt(order.get("coupon_discount"))
	if discount:
		_set_if_present(document, "apply_discount_on", "Grand Total")
		_set_if_present(document, "discount_amount", discount)

	document.flags.ignore_permissions = True
	try:
		document.insert()
	except frappe.DuplicateEntryError:
		# Another worker created it between our check and the insert.
		existing = frappe.db.get_value(
			ORDER_MAP_DOCTYPE, {"easyorders_order_id": order.get("id")}, "document_name"
		)
		if existing:
			return frappe.get_doc(mode, existing)
		raise

	if settings.auto_submit:
		document.submit()

	record_mapping(order, document)
	ensure_payment_entry(order, document)
	log(
		"Outbound",
		"order_created",
		message="{} #{} → {}".format(order.get("number") or "", order.get("id") or "", document.name),
		easyorders_order_id=order.get("id") or "",
		reference_doctype=document.doctype,
		reference_name=document.name,
	)
	return document


def record_mapping(order, document):
	mapping = frappe.new_doc(ORDER_MAP_DOCTYPE)
	mapping.easyorders_order_id = order.get("id")
	mapping.easyorders_number = order.get("number")
	mapping.status = order.get("status")
	mapping.payment_status = order.get("payment_status")
	mapping.payment_method = order.get("payment_method")
	mapping.document_type = document.doctype
	mapping.document_name = document.name
	mapping.customer = document.customer
	mapping.grand_total = flt(document.grand_total)
	mapping.last_synced_at = now_datetime()
	mapping.flags.ignore_permissions = True
	mapping.insert()
	return mapping


def update_mapping(mapping_name, order):
	frappe.db.set_value(
		ORDER_MAP_DOCTYPE,
		mapping_name,
		{
			"status": order.get("status"),
			"payment_status": order.get("payment_status"),
			"payment_method": order.get("payment_method"),
			"last_synced_at": now_datetime(),
		},
		update_modified=False,
	)
	settings = get_settings()
	if (order.get("status") or "") in RELEASED_STATUSES:
		if settings.cancel_documents_on_cancel:
			cancel_document(mapping_name)
		else:
			log(
				"Inbound",
				"order_released",
				message="الطلب {} بقى «{}» والمستند سايب زي ما هو (إلغاء المستندات مقفول في الإعدادات).".format(
					order.get("number") or order.get("id"), order.get("status")
				),
				easyorders_order_id=order.get("id") or "",
			)


def cancel_document(mapping_name):
	mapping = frappe.get_doc(ORDER_MAP_DOCTYPE, mapping_name)
	if not mapping.document_name:
		return
	document = frappe.get_doc(mapping.document_type, mapping.document_name)
	if document.docstatus == 1:
		document.flags.ignore_permissions = True
		document.cancel()
		log(
			"Outbound",
			"document_canceled",
			message="{} اتلغى لأن الطلب اتلغى في EasyOrders".format(document.name),
			easyorders_order_id=mapping.easyorders_order_id,
			reference_doctype=document.doctype,
			reference_name=document.name,
		)


# Customer
# --------

def find_customer_by_phone(phone):
	"""The customer whose contact carries this phone, matched on the last digits."""
	tail = phone_tail(phone)
	if not tail:
		return None
	rows = frappe.db.sql(
		"""
		select dl.link_name
		from `tabContact Phone` cp
		join `tabDynamic Link` dl
			on dl.parent = cp.parent and dl.parenttype = 'Contact' and dl.link_doctype = 'Customer'
		where cp.phone like %(like)s
		union
		select dl.link_name
		from `tabContact` c
		join `tabDynamic Link` dl
			on dl.parent = c.name and dl.parenttype = 'Contact' and dl.link_doctype = 'Customer'
		where c.mobile_no like %(like)s or c.phone like %(like)s
		limit 1
		""",
		{"like": "%{}".format(tail)},
		as_list=True,
	)
	return rows[0][0] if rows else None


def get_or_create_customer(order):
	existing = find_customer_by_phone(order.get("phone"))
	if existing:
		return existing

	settings = get_settings()
	name = (order.get("full_name") or "").strip() or "EasyOrders {}".format(order.get("number") or "")
	customer = frappe.new_doc("Customer")
	customer.customer_name = name[:140]
	customer.customer_type = "Individual"
	_set_if_present(customer, "customer_group", settings.customer_group)
	_set_if_present(customer, "territory", settings.territory)
	customer.flags.ignore_permissions = True
	customer.insert()

	contact = frappe.new_doc("Contact")
	contact.first_name = name[:140]
	if order.get("phone"):
		contact.append("phone_nos", {"phone": order.get("phone"), "is_primary_phone": 1, "is_primary_mobile_no": 1})
	if order.get("email"):
		contact.append("email_ids", {"email_id": order.get("email"), "is_primary": 1})
	contact.append("links", {"link_doctype": "Customer", "link_name": customer.name})
	contact.flags.ignore_permissions = True
	contact.insert()

	if order.get("address"):
		address = frappe.new_doc("Address")
		address.address_title = name[:140]
		address.address_type = "Shipping"
		address.address_line1 = (order.get("address") or "")[:140]
		_set_if_present(address, "city", order.get("city"))
		_set_if_present(address, "country", order.get("country") or "Egypt")
		if order.get("phone"):
			address.phone = order.get("phone")
		address.append("links", {"link_doctype": "Customer", "link_name": customer.name})
		address.flags.ignore_permissions = True
		address.insert()

	return customer.name


# Items
# -----

def resolve_item_code(line, cache=None):
	"""The ERPNext item for an order line: SKU from the product, then the variant."""
	cache = cache if cache is not None else {}
	key = (line.get("product_id"), line.get("variant_id"))
	if key in cache:
		return cache[key]

	product = client.get_product(line.get("product_id"))
	sku = None
	variant_id = line.get("variant_id")
	if variant_id:
		for variant in product.get("variants") or []:
			if variant.get("id") == variant_id:
				sku = variant.get("sku")
				break
	sku = sku or product.get("sku")

	item_code = find_item_by_sku(sku)
	if not item_code:
		raise EasyOrdersError(
			"مفيش صنف في ERPNext بالـ SKU «{}» (منتج {}). اعمل الصنف أو صحّح الـ SKU.".format(
				sku or "-", line.get("product_id")
			)
		)
	cache[key] = item_code
	return item_code


def find_item_by_sku(sku):
	if not sku:
		return None
	if frappe.db.exists("Item", sku):
		return sku
	barcode_item = frappe.db.get_value("Item Barcode", {"barcode": sku}, "parent")
	return barcode_item


# Payment
# -------

def ensure_payment_entry(order, document):
	"""A Payment Entry for a paid, cash-on-delivery order."""
	settings = get_settings()
	if (order.get("payment_status") or "") != "paid":
		return None
	methods = [part.strip().lower() for part in (settings.cod_payment_methods or "cod").split(",") if part.strip()]
	method = (order.get("payment_method") or "").lower()
	if methods and method not in methods:
		log(
			"Inbound",
			"payment_skipped",
			message="الطلب مدفوع بطريقة «{}» مش في قائمة الدفع عند الاستلام، فمفيش Payment Entry.".format(method),
			easyorders_order_id=order.get("id") or "",
		)
		return None
	if not settings.cod_account:
		raise EasyOrdersError("حدد حساب الدفع عند الاستلام في إعدادات EasyOrders.")
	if not document or document.docstatus != 1:
		log(
			"Inbound",
			"payment_skipped",
			message="المستند {} مش مُرحّل، فمفيش Payment Entry.".format(getattr(document, "name", "")),
			easyorders_order_id=order.get("id") or "",
		)
		return None

	existing = frappe.db.sql(
		"""select parent from `tabPayment Entry Reference`
		where reference_doctype = %s and reference_name = %s and docstatus < 2 limit 1""",
		(document.doctype, document.name),
	)
	if existing:
		return existing[0][0]

	amount = flt(document.grand_total)
	currency = document.get("currency") or settings.currency
	payment = frappe.new_doc("Payment Entry")
	payment.payment_type = "Receive"
	payment.company = document.company
	payment.party_type = "Customer"
	payment.party = document.customer
	payment.paid_from = frappe.db.get_value("Company", document.company, "default_receivable_account")
	payment.paid_to = settings.cod_account
	payment.paid_from_account_currency = currency
	payment.paid_to_account_currency = currency
	payment.source_exchange_rate = 1
	payment.target_exchange_rate = 1
	payment.paid_amount = amount
	payment.received_amount = amount
	payment.reference_no = "EO-{}".format(order.get("number") or "")
	payment.reference_date = today()
	payment.append(
		"references",
		{
			"reference_doctype": document.doctype,
			"reference_name": document.name,
			"total_amount": amount,
			"outstanding_amount": flt(document.get("outstanding_amount")) or amount,
			"allocated_amount": amount,
		},
	)
	payment.flags.ignore_permissions = True
	payment.insert()
	if settings.auto_submit:
		payment.submit()
	log(
		"Outbound",
		"payment_created",
		message="Payment Entry {} للطلب {}".format(payment.name, order.get("number") or order.get("id")),
		easyorders_order_id=order.get("id") or "",
		reference_doctype="Payment Entry",
		reference_name=payment.name,
	)
	return payment.name


def _set_if_present(document, fieldname, value):
	if value in (None, "") or not document.meta.has_field(fieldname):
		return
	document.set(fieldname, value)
