import importlib.util, os
import frappe

FIELDS = [
    {"dt": "Item Group", "fieldname": "custom_item_group_code", "fieldtype": "Data", "label": "كود المجموعة", "insert_after": "item_group_name", "in_list_view": 1},
    {"dt": "Stock Settings", "fieldname": "custom_item_code_mode", "fieldtype": "Select", "label": "طريقة كود السلعة", "options": "Hierarchical\nPlain", "default": "Hierarchical", "insert_after": "item_naming_by"},
]
GROUPS = {"المنتجات": "01", "Products": "01", "الخدمات": "02", "Services": "02",
          "المواد الخام": "03", "Raw Material": "03", "المجمعات الفرعية": "04",
          "Sub Assemblies": "04", "مستهلك": "05", "Consumables": "05"}

def fields():
    n = 0
    for f in FIELDS:
        if frappe.db.exists("Custom Field", f["dt"] + "-" + f["fieldname"]):
            continue
        d = frappe.new_doc("Custom Field"); d.update(f); d.insert(ignore_permissions=True); n += 1
    return n

def scripts(repo):
    def rd(p):
        with open(os.path.join(repo, "item-codes", p), encoding="utf-8") as h:
            return h.read()
    jobs = [("Item Code Auto Hierarchical", "Server Script", {"script_type": "DocType Event", "doctype_event": "Before Insert", "reference_doctype": "Item", "script": rd("server_script.py")}),
            ("Item Code Auto From Group", "Client Script", {"dt": "Item", "view": "Form", "script": rd("client_script.js")})]
    for name, dt, payload in jobs:
        if frappe.db.exists(dt, name):
            d = frappe.get_doc(dt, name); d.update(payload); d.flags.ignore_permissions = True; d.save()
        else:
            d = frappe.new_doc(dt); d.name = name; d.update(payload); d.insert(ignore_permissions=True)
    return len(jobs)

def groups():
    n = 0
    for g, c in GROUPS.items():
        if frappe.db.exists("Item Group", g) and not frappe.db.get_value("Item Group", g, "custom_item_group_code"):
            frappe.db.set_value("Item Group", g, "custom_item_group_code", c); n += 1
    return n

def translations(repo):
    p = os.path.join(repo, "translations", "apply_translations.py")
    spec = importlib.util.spec_from_file_location("shrh_tr", p)
    m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
    return {"rows": m.translations(), "labels": m.labels()}

def run(repo_dir=None):
    repo = repo_dir or os.environ.get("CUSTOMIZATIONS_DIR")
    if not repo or not os.path.isdir(repo):
        raise Exception('pass --kwargs {"repo_dir": "/path/to/repo/customizations"}')
    out = {"fields": fields(), "scripts": scripts(repo), "group_codes": groups(), "translations": translations(repo)}
    frappe.db.commit(); frappe.clear_cache(); print(out)
    return out
