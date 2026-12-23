import frappe


def boot_session(bootinfo):
    """بينبعت وضع الألوان بتاع المستخدم للواجهة."""
    variant = ""
    try:
        user = frappe.session.user
        if user and user != "Guest":
            variant = frappe.db.get_value("User", user, "custom_theme_variant") or ""
    except Exception:
        variant = ""
    bootinfo.eo_theme_variant = variant
