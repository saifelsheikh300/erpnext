import frappe


def after_migrate():
    try:
        frappe.reload_doc("ai_bridge", "doctype", "ai_bridge_settings", force=True)
        frappe.reload_doc("ai_bridge", "page", "ai", force=True)
    except Exception as e:
        print("AFTER_MIGRATE_ERR", e)


def diag():
    print("PAGE_EXISTS", frappe.db.exists("Page", "ai") or "NO")
    print("DOCTYPE_EXISTS", frappe.db.exists("DocType", "AI Bridge Settings") or "NO")
    print("SETUP_COMPLETE", frappe.is_setup_complete())
    print("COMPANIES", frappe.get_all("Company", pluck="name"))
    print("APPS", frappe.get_installed_apps())


def make_company():
    from frappe.desk.page.setup_wizard.setup_wizard import setup_complete
    if frappe.db.exists("Company", "Demo Co"):
        print("COMPANY_ALREADY Demo Co")
        return
    args = {
        "language": "en",
        "country": "Egypt",
        "timezone": "Africa/Cairo",
        "currency": "EGP",
        "company_name": "Demo Co",
        "company_abbr": "DEMO",
        "chart_of_accounts": "Standard",
        "domain": "Distribution",
        "fy_start_date": "2026-01-01",
        "fy_end_date": "2026-12-31",
    }
    res = setup_complete(args)
    print("SETUP_RESULT", res)
    print("COMPANY_NOW", frappe.get_all("Company", pluck="name"))
