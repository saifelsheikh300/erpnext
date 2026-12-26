import frappe, traceback
from frappe.utils import getdate

def area(name, fn):
    try:
        msg = fn()
        print("AREA %s: PASS %s" % (name, msg or ""))
        return True
    except Exception as e:
        print("AREA %s: FAIL %s" % (name, str(e)[:400]))
        traceback.print_exc()
        return False

state = {}

def _leaf(doctype):
    v = frappe.db.get_value(doctype, {"is_group": 0}, "name")
    if not v:
        raise Exception("no leaf %s on this site" % doctype)
    return v

def setup():
    # نفس مسار المستخدم: معالج إعداد ERPNext نفسه، مش إنشاء شركة بالسكربت
    if not frappe.get_all("Company", limit=1):
        from erpnext.setup.setup_wizard.setup_wizard import setup_complete
        y = getdate().year
        args = frappe._dict({
            "country": "Egypt", "currency": "EGP", "timezone": "Africa/Cairo",
            "company_name": "CI Test Co", "company_abbr": "CTC",
            "chart_of_accounts": "Standard", "domain": "Distribution",
            "fy_start_date": "%s-01-01" % y, "fy_end_date": "%s-12-31" % y,
            "language": "en", "setup_demo": 0,
        })
        setup_complete(args)
        frappe.db.commit()
    c = frappe.get_all("Company", pluck="name", limit=1)[0]
    state["company"] = c
    frappe.defaults.set_global_default("company", c)
    frappe.db.commit()
    state["currency"] = frappe.db.get_value("Company", c, "default_currency")
    wh = frappe.get_all("Warehouse", filters={"company": c, "is_group": 0,
                        "warehouse_type": ["!=", "Transit"]}, pluck="name", limit=1)
    if not wh:
        dwh = frappe.db.get_single_value("Stock Settings", "default_warehouse")
        wh = [dwh] if dwh else []
    if not wh:
        raise Exception("no warehouse for company %s" % c)
    state["warehouse"] = wh[0]
    state["customer_group"] = _leaf("Customer Group")
    state["supplier_group"] = _leaf("Supplier Group")
    state["item_group"] = _leaf("Item Group")
    state["territory"] = _leaf("Territory")
    if not frappe.db.exists("Item", "CI-ITEM-1"):
        item = {"doctype": "Item", "item_code": "CI-ITEM-1", "item_name": "CI Item",
                "item_group": state["item_group"], "stock_uom": "Nos", "is_stock_item": 1}
        if frappe.db.exists("Custom Field", "Item-custom_eo_sku"):
            item["custom_eo_sku"] = "CI-SKU-1"
        frappe.get_doc(item).insert(ignore_permissions=True)
    frappe.db.commit()
    state["item"] = "CI-ITEM-1"
    return "company=%s currency=%s warehouse=%s cg=%s sg=%s ig=%s terr=%s" % (
        c, state.get("currency"), wh[0], state["customer_group"], state["supplier_group"],
        state["item_group"], state["territory"])

def sale():
    if not state.get("item"):
        raise Exception("setup failed, no item")
    if not state.get("customer"):
        cust = frappe.get_doc({"doctype": "Customer", "customer_name": "CI Customer",
                               "customer_type": "Individual", "customer_group": state["customer_group"],
                               "territory": state["territory"]})
        cust.insert(ignore_permissions=True)
        state["customer"] = cust.name
    si = frappe.get_doc({"doctype": "Sales Invoice", "customer": state["customer"],
                         "company": state["company"], "update_stock": 1,
                         "currency": state.get("currency"),
                         "selling_price_list": "Standard Selling",
                         "price_list_currency": state.get("currency"),
                         "plc_conversion_rate": 1,
                         "items": [{"item_code": state["item"], "qty": 2, "rate": 100,
                                    "warehouse": state["warehouse"]}]})
    si.insert(ignore_permissions=True)
    si.submit()
    frappe.db.commit()
    gl = frappe.db.sql("select sum(debit), sum(credit) from `tabGL Entry` where voucher_type='Sales Invoice' and voucher_no=%s", si.name)[0]
    if not gl or gl[0] is None:
        raise Exception("no GL Entry for %s" % si.name)
    state["si"] = si.name
    return "%s docstatus=%s total=%s GL debit=%s credit=%s" % (si.name, si.docstatus, si.grand_total, gl[0], gl[1])

def purchase():
    if not state.get("supplier"):
        sup = frappe.get_doc({"doctype": "Supplier", "supplier_name": "CI Supplier",
                              "supplier_group": state["supplier_group"]})
        sup.insert(ignore_permissions=True)
        state["supplier"] = sup.name
    pr = frappe.get_doc({"doctype": "Purchase Receipt", "supplier": state["supplier"],
                         "company": state["company"],
                         "items": [{"item_code": state["item"], "qty": 5, "rate": 80,
                                    "warehouse": state["warehouse"]}]})
    pr.insert(ignore_permissions=True)
    pr.submit()
    frappe.db.commit()
    sle = frappe.db.sql("select sum(actual_qty) from `tabStock Ledger Entry` where voucher_type='Purchase Receipt' and voucher_no=%s and is_cancelled=0", pr.name)[0][0]
    state["pr"] = pr.name
    return "%s docstatus=%s SLE qty=%s" % (pr.name, pr.docstatus, sle)

def stock():
    if not state.get("item"):
        raise Exception("setup failed, no item")
    q0 = frappe.db.sql("select sum(actual_qty) from `tabBin` where item_code=%s and warehouse=%s", (state["item"], state["warehouse"]))[0][0] or 0
    se = frappe.get_doc({"doctype": "Stock Entry", "stock_entry_type": "Material Issue",
                         "company": state["company"],
                         "items": [{"item_code": state["item"], "qty": 1, "s_warehouse": state["warehouse"]}]})
    se.insert(ignore_permissions=True)
    se.submit()
    frappe.db.commit()
    q1 = frappe.db.sql("select sum(actual_qty) from `tabBin` where item_code=%s and warehouse=%s", (state["item"], state["warehouse"]))[0][0] or 0
    if abs((q0 - q1) - 1) > 0.001:
        raise Exception("stock did not move: before=%s after=%s" % (q0, q1))
    return "%s qty %s -> %s" % (se.name, q0, q1)

def accounting():
    row = frappe.db.sql("select sum(debit), sum(credit), count(*) from `tabGL Entry` where is_cancelled=0")[0]
    d, c, n = row[0], row[1], row[2]
    if not n:
        raise Exception("no GL entries at all")
    if d is None or c is None:
        raise Exception("GL sums are NULL (debit=%s credit=%s rows=%s)" % (d, c, n))
    if abs((d or 0) - (c or 0)) > 0.01:
        raise Exception("GL not balanced: debit=%s credit=%s" % (d, c))
    return "debit=%s credit=%s gl_rows=%s" % (d, c, n)

def eo_bridge():
    from eo_bridge.orders import handle_order_created
    missing = [x for x in ["EO Bridge Settings", "EO Order Link", "EO Webhook Event", "EO Payment Map"]
               if not frappe.db.exists("DocType", x)]
    if missing:
        raise Exception("missing doctypes: %s" % missing)
    ev = frappe.get_doc({"doctype": "EO Webhook Event", "event_key": "CI-EV-1",
                         "event_type": "orders", "payload": "{}"})
    ev.insert(ignore_permissions=True)
    frappe.db.commit()
    payload = {"id": "CI-EO-1", "phone": "01000000000", "full_name": "CI EO Customer",
               "status": "pending", "payment_method": "cod", "cost": 200, "shipping_cost": 0,
               "total_cost": 200,
               "cart_items": [{"quantity": 2, "price": 100, "product": {"sku": "CI-SKU-1"}}]}
    res = handle_order_created(ev.name, payload)
    frappe.db.commit()
    so = frappe.db.get_value("EO Order Link", {"eo_order_id": "CI-EO-1"}, "sales_order")
    if not so:
        raise Exception("no Sales Order linked: %s" % (res,))
    so_doc = frappe.get_doc("Sales Order", so)
    so_wh = so_doc.items[0].warehouse if so_doc.items else ""
    import inspect as _inspect
    from eo_bridge.orders import _warehouse as _wh_fn
    code = "b130f2d" if "Stock Settings" in _inspect.getsource(_wh_fn) else "pre-b130f2d"
    return "state=%s sales_order=%s so_warehouse=%s wh_code=%s" % (
        res.get("state") if isinstance(res, dict) else res, so, so_wh, code)


def eo_warehouse():
    """مسار اختيار المخزن اللي اتغير في b130f2d: Stock Settings الأول، وبعدها أول مستودع مش Transit."""
    import inspect as _inspect
    from eo_bridge.orders import _warehouse as _wh_fn
    src = _inspect.getsource(_wh_fn)
    settings = frappe.get_single("EO Bridge Settings")
    picked = _wh_fn(settings)
    stock_default = frappe.db.get_single_value("Stock Settings", "default_warehouse")
    company = state.get("company") or frappe.defaults.get_global_default("company")
    try:
        company_default = frappe.db.get_value("Company", company, "default_warehouse") if company else None
    except Exception:
        company_default = "field-missing"
    if not picked:
        raise Exception("_warehouse() رجّع None مع وجود شركة %s" % company)
    if not frappe.db.exists("Warehouse", picked):
        raise Exception("المخزن المختار مش موجود: %s" % picked)
    is_group = frappe.db.get_value("Warehouse", picked, "is_group")
    if is_group:
        raise Exception("المخزن المختار مجموعة مش مخزن فعلي: %s" % picked)
    wh_type = frappe.db.get_value("Warehouse", picked, "warehouse_type")
    if wh_type == "Transit":
        raise Exception("المخزن المختار Transit: %s" % picked)
    return "picked=%s stock_default=%s company_default=%s is_group=%s type=%s code=%s" % (
        picked, stock_default or "", company_default or "", is_group, wh_type or "",
        "b130f2d" if "Stock Settings" in src else "pre-b130f2d")

def counts():
    return {"sales_invoices": frappe.db.count("Sales Invoice"),
            "gl_entries": frappe.db.count("GL Entry"),
            "items": frappe.db.count("Item")}

def run():
    ok = 0
    total = 0
    for name, fn in (("setup", setup), ("purchase", purchase), ("sale", sale),
                     ("stock", stock), ("accounting", accounting), ("eo_bridge", eo_bridge),
                     ("eo_warehouse", eo_warehouse)):
        total += 1
        if area(name, fn):
            ok += 1
    print("AREAS_OK %s/%s" % (ok, total))
    return ok == total
