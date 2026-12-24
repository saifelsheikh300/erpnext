import json
import os

import frappe

FIXTURE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "restore_app", "fixtures", "workspace.json")
LABEL = "النسخ الاحتياطية"


def after_install():
    load_workspace()


def after_migrate():
    load_workspace()


def load_workspace():
    data = json.load(open(FIXTURE, encoding="utf-8"))
    if frappe.db.exists("Workspace", LABEL):
        ws = frappe.get_doc("Workspace", LABEL)
    else:
        ws = frappe.new_doc("Workspace")
        ws.update({"label": LABEL, "title": LABEL, "module": "Restore App", "public": 1,
                   "is_hidden": 0, "icon": "backup", "parent_page": "Tools", "sequence": 9})
    ws.content = json.dumps(data["content"], ensure_ascii=False)
    ws.set("links", [])
    for row in data["links"]:
        ws.append("links", row)
    ws.set("shortcuts", [])
    for row in data.get("shortcuts") or []:
        ws.append("shortcuts", row)
    ws.save(ignore_permissions=True)
    frappe.db.commit()
    return ws.name
