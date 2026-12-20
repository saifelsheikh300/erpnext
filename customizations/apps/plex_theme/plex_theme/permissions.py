import frappe

VIDEO_USER = "video@shrh.local"

VIDEO_ROLES = [
    "System Manager",
    "Accounts Manager",
    "Accounts User",
    "Stock Manager",
    "Stock User",
    "Sales Manager",
    "Sales User",
    "Purchase Manager",
    "Purchase User",
    "Manufacturing Manager",
    "Manufacturing User",
    "Item Manager",
    "HR Manager",
    "HR User",
    "Projects Manager",
    "Projects User",
    "Maintenance Manager",
    "Support Team",
    "Knowledge Base Editor",
]


def run(dry_run=False):
    """Create the tutorial recording user with the same roles as the live site.

    Only adds what is missing: it never removes a role and never touches other
    users. Safe to run more than once. No password is set here - use
    `bench --site <site> set-password` afterwards.
    """
    result = {"user": VIDEO_USER, "created": False, "roles_added": []}

    if not frappe.db.exists("User", VIDEO_USER):
        result["created"] = True
        result["roles_added"] = list(VIDEO_ROLES)
        if not dry_run:
            doc = frappe.get_doc(
                {
                    "doctype": "User",
                    "email": VIDEO_USER,
                    "first_name": "Recording User",
                    "user_type": "System User",
                    "send_welcome_email": 0,
                }
            )
            doc.insert(ignore_permissions=True)
            doc.add_roles(*VIDEO_ROLES)
            doc.save(ignore_permissions=True)
    else:
        doc = frappe.get_doc("User", VIDEO_USER)
        have = {r.role for r in doc.roles}
        missing = [r for r in VIDEO_ROLES if r not in have]
        if missing:
            result["roles_added"] = missing
            if not dry_run:
                doc.add_roles(*missing)
                doc.save(ignore_permissions=True)

    if not dry_run:
        frappe.db.commit()

    return result
