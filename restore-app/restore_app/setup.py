import json

import frappe


def after_install():
    make_workspace()


def after_migrate():
    """المواقع المثبتة قبل إعادة التسمية: بدّل لينك الصفحة من backups لـrestore_backups."""
    fix_workspace_links()


def fix_workspace_links():
    name = "النسخ الاحتياطية"
    if not frappe.db.exists("Workspace", name):
        return
    ws = frappe.get_doc("Workspace", name)
    content = ws.content or ""
    if '"link_to": "backups"' not in content:
        return
    ws.content = content.replace('"link_to": "backups"', '"link_to": "restore_backups"')
    ws.save(ignore_permissions=True)
    frappe.db.commit()


def make_workspace():
    """يعمل صفحة Workspace اسمها «النسخ الاحتياطية» تحت Tools."""
    name = "النسخ الاحتياطية"
    if frappe.db.exists("Workspace", name):
        return
    content = json.dumps([
        {"id": "hdr1", "type": "header", "data": {"text": "<span class=\"h4\">النسخ الاحتياطية</span>", "col": 12}},
        {"id": "card1", "type": "card", "data": {"card_name": "استيراد نسخة احتياطية",
                                                 "col": 4,
                                                 "links": [{"type": "Link", "link_type": "DocType",
                                                            "link_to": "Database Restore",
                                                            "label": "Database Restore"}]}},
        {"id": "sp1", "type": "spacer", "data": {"col": 12}},
        {"id": "card2", "type": "card", "data": {"card_name": "الصفحة",
                                                 "col": 4,
                                                 "links": [{"type": "Link", "link_type": "Page",
                                                            "link_to": "restore_backups",
                                                            "label": "النسخ الاحتياطية"}]}},
    ], ensure_ascii=False)
    ws = frappe.get_doc({
        "doctype": "Workspace",
        "label": name,
        "title": name,
        "module": "Restore App",
        "public": 1,
        "is_hidden": 0,
        "parent_page": "Tools",
        "icon": "backup",
        "content": content,
        "sequence": 9,
    })
    ws.insert(ignore_permissions=True)
    frappe.db.commit()
