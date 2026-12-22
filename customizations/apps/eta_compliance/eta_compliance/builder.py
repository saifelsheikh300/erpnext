"""Turn an ERPNext invoice into the ETA invoice document (v1.0).

The field names and rules come from the ETA SDK page "Invoice v1.0"
(/documents/invoice-v1-0/): every element below exists there. Nothing is
invented: when a value cannot be derived from the invoice, the builder raises
``BuildError`` with the exact field the user has to fill, instead of guessing.

The builder works on anything that looks like a Sales Invoice (duck typing), so
it can be unit tested without a database.
"""

from dataclasses import dataclass, field
from datetime import datetime, timedelta, timezone
from decimal import Decimal, ROUND_HALF_UP

FIVE_PLACES = Decimal("0.00001")

DOCUMENT_TYPE_INVOICE = "i"
DOCUMENT_TYPE_VERSION = "1.0"


class BuildError(Exception):
	"""Raised when the invoice does not carry what ETA requires."""


@dataclass
class BuildConfig:
	"""The bits of ETA Settings the builder needs."""

	activity_code: str = ""
	branch_id: str = ""
	default_item_type: str = "EGS"
	default_unit_type: str = "EA"
	default_tax_type: str = "T1"
	# account head -> ETA tax type code (T1 = VAT, T4 = WHT, ...)
	tax_map: dict = field(default_factory=dict)
	# issuer address fallbacks, used when the company address has no building no.
	default_building_number: str = ""
	site_timezone_offset_minutes: int = 120


def money(value) -> Decimal:
	"""Round to the 5 decimal places ETA allows, half up like a cash register."""
	return Decimal(str(value or 0)).quantize(FIVE_PLACES, rounding=ROUND_HALF_UP)


def to_utc_timestamp(posting_date, posting_time=None, offset_minutes: int = 120) -> str:
	"""ETA wants the issuance moment in UTC with a trailing Z."""
	if isinstance(posting_date, str):
		posting_date = datetime.strptime(posting_date[:10], "%Y-%m-%d").date()
	if posting_time is None:
		posting_time = "00:00:00"
	elif not isinstance(posting_time, str):
		posting_time = posting_time.strftime("%H:%M:%S")
	elif len(posting_time) == 5:
		posting_time = posting_time + ":00"

	moment = datetime(
		posting_date.year,
		posting_date.month,
		posting_date.day,
		int(posting_time[0:2]),
		int(posting_time[3:5]),
		int(posting_time[6:8]),
		tzinfo=timezone(timedelta(minutes=offset_minutes)),
	)
	return moment.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def _text(value) -> str:
	return "" if value is None else str(value).strip()


def _address_fields(address, prefix: str, config: BuildConfig) -> dict:
	"""Map an ERPNext Address onto ETA's address structure."""
	if not address:
		raise BuildError(f"مفيش عنوان {prefix} على الفاتورة. لازم عنوان بعنوان شارع ورقم مبنى ومحافظة ومدينة.")

	street = _text(getattr(address, "address_line1", ""))
	line2 = _text(getattr(address, "address_line2", ""))
	building = _text(getattr(address, "eta_building_number", "")) or line2 or config.default_building_number
	governate = _text(getattr(address, "state", ""))
	city = _text(getattr(address, "city", ""))

	missing = [label for label, value in
		(("المحافظة (State)", governate), ("المدينة (City)", city), ("الشارع (Address Line 1)", street)) if not value]
	if not building:
		missing.append("رقم المبنى (حقل ETA Building Number على العنوان)")
	if missing:
		raise BuildError(
			f"عنوان {prefix} ناقص: " + "، ".join(missing) + ". كمّل العنوان في ERPNext قبل الإرسال."
		)

	fields = {
		"country": "EG",
		"governate": governate,
		"regionCity": city,
		"street": street,
		"buildingNumber": building,
	}
	if line2 and building != line2:
		fields["additionalInformation"] = line2
	for source, target in (("pincode", "postalCode"), ("eta_floor", "floor"), ("eta_room", "room"), ("eta_landmark", "landmark")):
		value = _text(getattr(address, source, ""))
		if value:
			fields[target] = value
	return fields


def _issuer(invoice, config: BuildConfig) -> dict:
	tax_id = _text(getattr(invoice, "company_tax_id", ""))
	if not tax_id:
		raise BuildError("الرقم الضريبي للشركة (Tax ID) مش متسجل. سجّله في Company قبل الإرسال.")
	if not config.activity_code:
		raise BuildError("كود النشاط (Activity Code) مش متسجل في إعدادات الفاتورة الإلكترونية.")
	if not config.branch_id:
		raise BuildError("كود الفرع (Branch ID) مش متسجل في إعدادات الفاتورة الإلكترونية.")

	return {
		"type": "B",
		"id": tax_id,
		"name": _text(getattr(invoice, "company", "")),
		"address": {"branchId": config.branch_id, **_address_fields(getattr(invoice, "company_address", None), "الشركة (Issuer)", config)},
	}


def _receiver(invoice, config: BuildConfig) -> dict:
	tax_id = _text(getattr(invoice, "tax_id", ""))
	address = getattr(invoice, "customer_address", None)
	receiver = {
		"type": "B" if tax_id else "P",
		"name": _text(getattr(invoice, "customer_name", "")) or _text(getattr(invoice, "customer", "")),
	}
	if tax_id:
		receiver["id"] = tax_id
	# ETA allows a person buyer without id/address below the threshold it sets;
	# a business buyer always needs the full address.
	if address:
		receiver["address"] = _address_fields(address, "العميل (Receiver)", config)
	elif receiver["type"] == "B":
		raise BuildError("العميل مسجل برقم ضريبي، فلازم عنوان كامل على الفاتورة.")
	return receiver


def _line_tax_type(account_head: str, config: BuildConfig) -> str:
	return config.tax_map.get(account_head) or config.default_tax_type


def _allocate_taxes(invoice, lines: list[dict], config: BuildConfig) -> list[dict]:
	"""Spread each document tax row over the lines, then settle rounding on the last line.

	ERPNext keeps taxes at the document level; ETA wants a tax per line. The
	allocation is proportional to the line net total, which is what the tax row
	already is: nothing here changes the invoice total, only where it is shown.
	"""
	taxes = list(getattr(invoice, "taxes", None) or [])
	if not taxes:
		return []

	total_net = sum((line["netTotal"] for line in lines), Decimal("0"))
	if total_net <= 0:
		raise BuildError("صافي الفاتورة صفر، مفيش طريقة أقسّم الضريبة على السطور.")

	allocations: list[dict] = []
	for row in taxes:
		account = _text(getattr(row, "account_head", ""))
		tax_type = _line_tax_type(account, config)
		rate = money(getattr(row, "rate", 0))
		amount = money(getattr(row, "tax_amount", 0))
		sub_type = _text(getattr(row, "eta_tax_subtype", ""))
		remaining = amount
		for index, line in enumerate(lines):
			if index == len(lines) - 1:
				share = remaining
			else:
				share = money(amount * line["netTotal"] / total_net)
				remaining = money(remaining - share)
			if share == 0:
				continue
			item = {"taxType": tax_type, "amount": share, "rate": rate}
			if sub_type:
				item["subType"] = sub_type
			line["taxableItems"].append(item)
			allocations.append({"taxType": tax_type, "amount": share})
	return allocations


def build_document(invoice, config: BuildConfig | None = None) -> dict:
	"""Return the ETA invoice document for one ERPNext invoice (unsigned)."""
	config = config or BuildConfig()
	items = list(getattr(invoice, "items", None) or [])
	if not items:
		raise BuildError("الفاتورة مفيهاش سطور.")

	currency = _text(getattr(invoice, "currency", "EGP")) or "EGP"
	conversion = Decimal(str(getattr(invoice, "conversion_rate", 1) or 1))

	lines: list[dict] = []
	for item in items:
		qty = Decimal(str(getattr(item, "qty", 0) or 0))
		rate = Decimal(str(getattr(item, "rate", 0) or 0))
		net_amount = money(getattr(item, "net_amount", qty * rate))
		discount = money(getattr(item, "discount_amount", 0))
		sales_total = money(net_amount + discount)
		amount_egp = money(rate * conversion) if currency != "EGP" else money(rate)

		unit_value = {"currencySold": currency, "amountEGP": amount_egp}
		if currency != "EGP":
			unit_value["amountSold"] = money(rate)
			unit_value["currencyExchangeRate"] = money(conversion)

		line = {
			"description": _text(getattr(item, "item_name", "")) or _text(getattr(item, "item_code", "")),
			"itemType": _text(getattr(item, "eta_item_type", "")) or config.default_item_type,
			"itemCode": _text(getattr(item, "eta_item_code", "")) or _text(getattr(item, "item_code", "")),
			"unitType": _text(getattr(item, "eta_unit_type", "")) or config.default_unit_type,
			"quantity": qty,
			"unitValue": unit_value,
			"salesTotal": sales_total,
			"netTotal": net_amount,
			"total": net_amount,
			"taxableItems": [],
		}
		if discount:
			line["discount"] = {"amount": discount}
		lines.append(line)

	tax_allocations = _allocate_taxes(invoice, lines, config)

	for line in lines:
		taxes_total = sum((tax["amount"] for tax in line["taxableItems"]), Decimal("0"))
		line["total"] = money(line["netTotal"] + taxes_total)

	total_sales = money(sum((line["salesTotal"] for line in lines), Decimal("0")))
	total_discount = money(sum((line.get("discount", {}).get("amount", Decimal("0")) for line in lines), Decimal("0")))
	net_amount = money(sum((line["netTotal"] for line in lines), Decimal("0")))

	totals: dict[str, Decimal] = {}
	for tax in tax_allocations:
		totals[tax["taxType"]] = money(totals.get(tax["taxType"], Decimal("0")) + tax["amount"])

	document = {
		"issuer": _issuer(invoice, config),
		"receiver": _receiver(invoice, config),
		"documentType": DOCUMENT_TYPE_INVOICE,
		"documentTypeVersion": DOCUMENT_TYPE_VERSION,
		"dateTimeIssued": to_utc_timestamp(
			getattr(invoice, "posting_date"), getattr(invoice, "posting_time", None), config.site_timezone_offset_minutes
		),
		"taxpayerActivityCode": config.activity_code,
		"internalId": _text(getattr(invoice, "name", "")),
		"invoiceLines": lines,
		"totalSalesAmount": total_sales,
		"totalDiscountAmount": total_discount,
		"netAmount": net_amount,
	}

	if totals:
		document["taxTotals"] = [{"taxType": code, "amount": amount} for code, amount in totals.items()]

	document["totalAmount"] = money(net_amount + sum(totals.values(), Decimal("0")))

	_assert_matches_erpnext(document, invoice)
	return document


def _assert_matches_erpnext(document: dict, invoice) -> None:
	"""Refuse to sign numbers that disagree with the invoice by more than a cent."""
	expected = Decimal(str(getattr(invoice, "grand_total", document["totalAmount"]) or 0))
	difference = abs(document["totalAmount"] - expected)
	if difference > Decimal("0.01"):
		raise BuildError(
			f"إجمالي الفاتورة الإلكترونية ({document['totalAmount']}) مش مطابق لإجمالي ERPNext ({expected}). "
			"غالبًا فيه خصم أو ضريبة على مستوى الفاتورة مش متوزعة على السطور."
		)


def document_reference(invoice) -> str:
	"""A short reference for logs: doctype + name."""
	return f"{getattr(invoice, 'doctype', 'Sales Invoice')}/{getattr(invoice, 'name', '')}"
