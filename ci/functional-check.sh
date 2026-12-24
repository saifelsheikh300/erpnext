#!/usr/bin/env bash
# CI: clean install (the real installer), then functional checks on the fresh site.
set -x
cd "$GITHUB_WORKSPACE" || exit 1
INSTALL_HR=0 bash install-bench-ubuntu.sh 2>&1 | tail -40
B="$HOME/frappe/frappe-bench"
SITE=site1.local
cd "$B" || exit 1

env/bin/python - 2>&1 <<'PY' | tee /tmp/fc.out
import frappe, traceback
frappe.init(site="site1.local", sites_path="sites")
frappe.connect()
frappe.set_user("Administrator")

def area(name, fn):
    try:
        msg = fn()
        print("AREA %s: PASS %s" % (name, msg or ""))
    except Exception as e:
        print("AREA %s: FAIL %s" % (name, str(e)[:300]))
        traceback.print_exc()

state = {}

def setup():
    comp = frappe.get_all("Company", pluck="name", limit=1)
    if not comp:
        d = frappe.get_doc({"doctype": "Company", "company_name": "CI Test Co",
                            "country": "Egypt", "default_currency": "EGP",
                            "chart_of_accounts": "Standard"})
        d.insert(ignore_permissions=True)
        frappe.db.commit()
        comp = [d.name]
    c = comp[0]
    state["company"] = c
    frappe.defaults.set_global_default("company", c)
    frappe.db.set_single_value("Global Defaults", "default_company", c)
    frappe.db.commit()
    wh = frappe.get_all("Warehouse", filters={"company": c, "is_group": 0}, pluck="name", limit=1)
    state["warehouse"] = wh[0] if wh else None
    if not state["warehouse"]:
        raise Exception("no warehouse for company %s" % c)
    if not frappe.db.exists("Item", "CI-ITEM-1"):
        it = frappe.get_doc({"doctype": "Item", "item_code": "CI-ITEM-1", "item_name": "CI Item",
                             "item_group": "All Item Groups", "stock_uom": "Nos",
                             "is_stock_item": 1, "custom_eo_sku": "CI-SKU-1"})
        it.insert(ignore_permissions=True)
    state["item"] = "CI-ITEM-1"
    frappe.db.commit()
    return "company=%s warehouse=%s" % (c, state["warehouse"])

def sale():
    if not frappe.db.exists("Customer", "CI-Customer"):
        c = frappe.get_doc({"doctype": "Customer", "customer_name": "CI Customer",
                            "customer_type": "Individual", "customer_group": "All Customer Groups",
                            "territory": "All Territories"})
        c.insert(ignore_permissions=True)
    si = frappe.get_doc({"doctype": "Sales Invoice", "customer": "CI-Customer",
                         "company": state["company"], "update_stock": 1,
                         "items": [{"item_code": state["item"], "qty": 2, "rate": 100,
                                    "warehouse": state["warehouse"]}]})
    si.insert(ignore_permissions=True)
    si.submit()
    frappe.db.commit()
    gl = frappe.db.sql("select sum(debit), sum(credit) from `tabGL Entry` where voucher_type='Sales Invoice' and voucher_no=%s", si.name)
    state["si"] = si.name
    if not gl or not gl[0][0]:
        raise Exception("no GL Entry for %s" % si.name)
    return "%s docstatus=%s grand_total=%s GL debit=%s credit=%s" % (si.name, si.docstatus, si.grand_total, gl[0][0], gl[0][1])

def purchase():
    if not frappe.db.exists("Supplier", "CI-Supplier"):
        s = frappe.get_doc({"doctype": "Supplier", "supplier_name": "CI Supplier",
                            "supplier_group": "All Supplier Groups"})
        s.insert(ignore_permissions=True)
    pr = frappe.get_doc({"doctype": "Purchase Receipt", "supplier": "CI-Supplier",
                         "company": state["company"],
                         "items": [{"item_code": state["item"], "qty": 5, "rate": 80,
                                    "warehouse": state["warehouse"]}]})
    pr.insert(ignore_permissions=True)
    pr.submit()
    frappe.db.commit()
    sle = frappe.db.sql("select sum(actual_qty) from `tabStock Ledger Entry` where voucher_type='Purchase Receipt' and voucher_no=%s and is_cancelled=0", pr.name)
    state["pr"] = pr.name
    return "%s docstatus=%s SLE qty=%s" % (pr.name, pr.docstatus, sle[0][0] if sle else None)

def stock():
    qty_before = frappe.db.sql("select sum(actual_qty) from `tabBin` where item_code=%s and warehouse=%s", (state["item"], state["warehouse"]))[0][0] or 0
    se = frappe.get_doc({"doctype": "Stock Entry", "stock_entry_type": "Material Issue",
                         "company": state["company"],
                         "items": [{"item_code": state["item"], "qty": 1, "s_warehouse": state["warehouse"]}]})
    se.insert(ignore_permissions=True)
    se.submit()
    frappe.db.commit()
    qty_after = frappe.db.sql("select sum(actual_qty) from `tabBin` where item_code=%s and warehouse=%s", (state["item"], state["warehouse"]))[0][0] or 0
    if abs((qty_before - qty_after) - 1) > 0.001:
        raise Exception("stock did not move: before=%s after=%s" % (qty_before, qty_after))
    return "%s qty %s -> %s" % (se.name, qty_before, qty_after)

def accounting():
    rows = frappe.db.sql("""select sum(debit) d, sum(credit) c from `tabGL Entry`
                            where is_cancelled=0 and voucher_type in ('Sales Invoice','Purchase Receipt','Stock Entry')""")
    d, c = rows[0]
    if abs((d or 0) - (c or 0)) > 0.01:
        raise Exception("GL not balanced: debit=%s credit=%s" % (d, c))
    pl = frappe.db.sql("select count(*) from `tabGL Entry` where is_cancelled=0")
    return "debit=%s credit=%s gl_rows=%s" % (d, c, pl[0][0])

def eo_bridge():
    from eo_bridge.orders import handle_order_created
    missing = [d for d in ["EO Bridge Settings","EO Order Link","EO Webhook Event","EO Payment Map"]
               if not frappe.db.exists("DocType", d)]
    if missing:
        raise Exception("missing doctypes: %s" % missing)
    ev = frappe.get_doc({"doctype": "EO Webhook Event", "event_type": "orders", "payload": "{}"})
    ev.insert(ignore_permissions=True)
    frappe.db.commit()
    payload = {"id": "CI-EO-1", "store_id": None, "phone": "01000000000", "full_name": "CI EO Customer",
               "status": "pending", "payment_method": "cod", "cost": 200, "shipping_cost": 0,
               "total_cost": 200,
               "cart_items": [{"quantity": 2, "price": 100, "product": {"sku": "CI-SKU-1"}}]}
    res = handle_order_created(ev.name, payload)
    frappe.db.commit()
    so = frappe.db.get_value("EO Order Link", {"eo_order_id": "CI-EO-1"}, "sales_order")
    if not so:
        raise Exception("no Sales Order linked: %s" % (res,))
    return "state=%s sales_order=%s" % (res.get("state") if isinstance(res, dict) else res, so)

area("setup", setup)
area("sale", sale)
area("purchase", purchase)
area("stock", stock)
area("accounting", accounting)
area("eo_bridge", eo_bridge)
PY

echo "=== BACKUP + RESTORE ==="
BK=$(ls -t "$B"/sites/$SITE/private/backups/*-database.sql.gz 2>/dev/null | head -1)
bench --site "$SITE" backup --with-files > /tmp/bk.log 2>&1
echo "BACKUP_RC=$?"
BK=$(ls -t "$B"/sites/$SITE/private/backups/*-database.sql.gz 2>/dev/null | head -1)
echo "BACKUP_FILE=$BK"
if [ -n "$BK" ]; then
  bench new-site restore.local --mariadb-root-password root --admin-password admin --no-mariadb-socket --force > /tmp/ns.log 2>&1
  echo "NEWSITE_RC=$?"
  bench --site restore.local restore "$BK" --mariadb-root-password root --yes > /tmp/rs.log 2>&1
  echo "RESTORE_RC=$?"
  tail -5 /tmp/rs.log
  A=$(bench --site "$SITE" mariadb "select count(*) from \`tabSales Invoice\`;" 2>/dev/null | tail -1)
  C=$(bench --site restore.local mariadb "select count(*) from \`tabSales Invoice\`;" 2>/dev/null | tail -1)
  echo "AREA backup_restore: source_invoices=$A restored_invoices=$C"
else
  echo "AREA backup_restore: FAIL no backup file produced"
fi
{
  echo '## functional checks'
  echo '```'
  grep -E "^AREA|^===|_RC=" /tmp/fc.out 2>/dev/null || true
  echo '```'
} >> "$GITHUB_STEP_SUMMARY"
