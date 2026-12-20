import csv, os, frappe
H = os.path.dirname(os.path.abspath(__file__))
L = {"قيد مخزون": "حركة مخزون", "قيود المخزون": "حركات المخزون", "سجل المستودع": "دفتر حركة المخزون", "إستلام المشتريات": "استلام المشتريات", "ملخص الأوراق المالية": "ملخص رصيد المخزون", "التبويب التاريخي للمخزن": "أعمار المخزون"}
def translations():
    n = 0
    for src, tr in csv.reader(open(os.path.join(H, "stock_fixes_ar.csv"), encoding="utf-8")):
        src, tr = src.strip(), tr.strip()
        if not src or not tr: continue
        nm = frappe.db.get_value("Translation", {"language": "ar", "source_text": src})
        if nm: frappe.db.set_value("Translation", nm, "translated_text", tr, update_modified=False)
        else: frappe.get_doc({"doctype": "Translation", "language": "ar", "source_text": src, "translated_text": tr}).insert(ignore_permissions=True)
        n += 1
    return n
def labels():
    d = frappe.get_doc("Workspace", "Stock"); c = 0
    for s in ("charts", "number_cards", "cards", "shortcuts", "links"):
        for r in d.get(s) or []:
            v = L.get((r.label or "").strip())
            if v: frappe.db.set_value(r.doctype, r.name, "label", v, update_modified=False); c += 1
    return c
def run():
    n = translations(); c = labels()
    frappe.db.commit(); frappe.clear_cache()
    print("translations=" + str(n) + " labels=" + str(c))
    return {"translations": n, "labels": c}
