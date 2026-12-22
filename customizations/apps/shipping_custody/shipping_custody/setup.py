"""Small install-recovery helpers for shipping_custody."""

import frappe


def cleanup_stale_module_defs():
	"""Remove orphaned module rows left by a failed install before migrate.

	Only removes rows for this app whose names are no longer listed in modules.txt.
	If a DocType still uses one, stop rather than orphaning live metadata.
	"""
	app = "shipping_custody"
	current_modules = set(frappe.get_module_list(app))
	module_names = frappe.get_all("Module Def", filters={"app_name": app}, pluck="name")
	stale = sorted(set(module_names) - current_modules)
	if not stale:
		print("No stale Module Def rows for shipping_custody.")
		return {"removed": []}

	linked = {
		name: frappe.get_all("DocType", filters={"module": name}, pluck="name")
		for name in stale
	}
	linked = {name: doctypes for name, doctypes in linked.items() if doctypes}
	if linked:
		details = "; ".join(f"{name}: {', '.join(doctypes)}" for name, doctypes in linked.items())
		frappe.throw(
			"Refusing to remove stale shipping_custody Module Def rows still used by DocTypes: " + details
		)

	for name in stale:
		frappe.delete_doc("Module Def", name, ignore_permissions=True)
	frappe.db.commit()
	frappe.clear_cache()
	print("Removed stale shipping_custody Module Def row(s): " + ", ".join(stale))
	return {"removed": stale}
