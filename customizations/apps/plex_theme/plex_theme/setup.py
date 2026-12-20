import importlib.util, os
import frappe


FIELDS = [
    {"dt": "Item Group", "fieldname": "custom_item_group_code", "fieldtype": "Data", "label": "كود المجموعة", "insert_after": "item_group_name", "in_list_view": 1},
    {"dt": "Stock Settings", "fieldname": "custom_item_code_mode", "fieldtype": "Select", "label": "طريقة كود السلعة", "options": "Hierarchical\nPlain", "default": "Hierarchical", "insert_after": "item_naming_by"},
]

# مجموعات السلع الأساسية: (الاسم الإنجليزي اللي ERPNext بينشئه على أي تثبيت جديد,
# الاسم العربي اللي موجود على الموقع الشغال, الكود)
# كود الصنف = كود المجموعة الأم (2) + كود المجموعة (2) + مسلسل (4)
STANDARD_GROUPS = [
    ("Products", "المنتجات", "01"),
    ("Services", "الخدمات", "02"),
    ("Raw Material", "المواد الخام", "03"),
    ("Sub Assemblies", "المجمعات الفرعية", "04"),
    ("Consumables", "مستهلك", "05"),
]

ROOT_GROUP = "All Item Groups"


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
            ("Item Code Auto From Group", "Client Script", {"dt": "Item", "view": "Form", "script": rd("client_script.js")}),
            ("Item Group Code Hint", "Client Script", {"dt": "Item Group", "view": "Form", "script": rd("item_group_client.js")})]
    for name, dt, payload in jobs:
        if frappe.db.exists(dt, name):
            d = frappe.get_doc(dt, name); d.update(payload); d.flags.ignore_permissions = True; d.save()
        else:
            d = frappe.new_doc(dt); d.name = name; d.update(payload); d.insert(ignore_permissions=True)
    return len(jobs)


def groups():
    """تأكيد إن المجموعات الأساسية موجودة، وإن كل واحدة ليها كود.

    التثبيت الجديد بيعمل المجموعات بالأسماء الإنجليزية، والموقع الشغال بالأسماء
    العربية. فبندور على العربي الأول، وبعده الإنجليزي، ولو الاتنين مش موجودين
    بننشئ المجموعة بالإنجليزي. الكود بيتحط مرة واحدة بس ومش بيتمسح ولا بيتغيّر.
    """
    created, coded, untouched = [], [], []
    for en, ar, code in STANDARD_GROUPS:
        name = None
        for cand in (ar, en):
            if frappe.db.exists("Item Group", cand):
                name = cand
                break
        if not name:
            doc = frappe.new_doc("Item Group")
            doc.item_group_name = en
            if frappe.db.exists("Item Group", ROOT_GROUP):
                doc.parent_item_group = ROOT_GROUP
            doc.insert(ignore_permissions=True)
            name = doc.name
            created.append(name)
        if not frappe.db.get_value("Item Group", name, "custom_item_group_code"):
            frappe.db.set_value("Item Group", name, "custom_item_group_code", code)
            coded.append(name + " = " + code)
        other = en if name == ar else ar
        if other != name and frappe.db.exists("Item Group", other):
            untouched.append(other)
    return {"created": created, "coded": coded, "same_code_left_alone": untouched}


def translations(repo):
    p = os.path.join(repo, "translations", "apply_translations.py")
    spec = importlib.util.spec_from_file_location("shrh_tr", p)
    m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
    return {"rows": m.translations(), "labels": m.labels()}


def check():
    """فحص سريع بعد التثبيت: بيرجع True/False لكل حاجة المفروض تكون موجودة."""
    rows = frappe.get_all("Item Group", fields=["name", "custom_item_group_code"])
    coded = {r["name"]: r["custom_item_group_code"] for r in rows if r["custom_item_group_code"]}
    missing = sorted(r["name"] for r in rows if not r["custom_item_group_code"] and r["name"] != ROOT_GROUP)
    return {
        "server_script_enabled": int(bool(frappe.conf.get("server_script_enabled"))),
        "app_installed": "plex_theme" in frappe.get_installed_apps(),
        "field_item_group_code": bool(frappe.db.exists("Custom Field", "Item Group-custom_item_group_code")),
        "field_item_code_mode": bool(frappe.db.exists("Custom Field", "Stock Settings-custom_item_code_mode")),
        "server_script": bool(frappe.db.exists("Server Script", "Item Code Auto Hierarchical")),
        "client_script_item": bool(frappe.db.exists("Client Script", "Item Code Auto From Group")),
        "client_script_item_group": bool(frappe.db.exists("Client Script", "Item Group Code Hint")),
        "groups_with_code": coded,
        "groups_without_code": missing,
    }


def run(repo_dir=None):
    repo = repo_dir or os.environ.get("CUSTOMIZATIONS_DIR")
    if not repo or not os.path.isdir(repo):
        raise Exception('pass --kwargs {"repo_dir": "/path/to/repo/customizations"}')
    out = {"fields": fields(), "scripts": scripts(repo), "groups": groups(), "translations": translations(repo)}
    frappe.db.commit(); frappe.clear_cache(); print(out)
    return out
