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
    if isinstance(data, list):
        data = data[0]
    if frappe.db.exists("Workspace", LABEL):
        ws = frappe.get_doc("Workspace", LABEL)
    else:
        ws = frappe.new_doc("Workspace")
    ws.label = LABEL
    ws.title = LABEL
    ws.module = "Restore App"
    ws.public = 1
    ws.is_hidden = 0
    ws.parent_page = "Tools"
    ws.sequence_id = 1.0
    ws.icon = "backup"
    content = data["content"]
    ws.content = content if isinstance(content, str) else json.dumps(content, ensure_ascii=False)
    ws.set("links", [])
    for row in data["links"]:
        ws.append("links", row)
    ws.set("shortcuts", [])
    for row in data.get("shortcuts") or []:
        ws.append("shortcuts", row)
    ws.save(ignore_permissions=True)
    frappe.db.commit()

    rows = frappe.get_all("Workspace Link", filters={"parent": ws.name}, fields=["type", "link_to"])
    cards = [r for r in rows if r["type"] == "Card Break"]
    links = [r for r in rows if r["type"] == "Link"]
    targets = [r["link_to"] for r in links]
    if len(cards) != 2 or len(links) != 2 or "backups" not in targets or "restore_backups" not in targets:
        frappe.throw("الـworkspace «%s» ناقص: لازم كارتين ولينكين (backups و restore_backups). الصفوف: %s" % (LABEL, rows))

    pos = frappe.db.get_value("Workspace", ws.name, ["parent_page", "is_hidden"], as_dict=True)
    if (pos.parent_page or "") != "Tools" or pos.is_hidden:
        frappe.throw("الـworkspace «%s» لازم يبان في السايدبار: parent_page = Tools و is_hidden = 0 (دلوقتي: %s)" % (LABEL, pos))

    return ws.name
