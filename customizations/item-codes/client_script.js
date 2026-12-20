// Auto item_code from Item Group codes: main(2) + sub(2) + serial(4)
function shrh_build_code(frm) {
	if (!frm.is_new() || frm.doc.item_code || !frm.doc.item_group) return;
	frappe.db.get_value("Item Group", frm.doc.item_group, ["custom_item_group_code", "parent_item_group"]).then(function (r) {
		var v = (r && r.message) || {};
		var codes = [];
		if (v.custom_item_group_code) codes.push(String(v.custom_item_group_code).trim());
		if (!v.parent_item_group) return finish(codes, frm);
		return frappe.db.get_value("Item Group", v.parent_item_group, ["custom_item_group_code", "parent_item_group"]).then(function (r2) {
			var w = (r2 && r2.message) || {};
			if (w.custom_item_group_code) codes.push(String(w.custom_item_group_code).trim());
			return finish(codes, frm);
		});
	});

	function finish(codes, frm) {
		if (!codes.length) return;
		if (codes.length === 1) codes.push("01");
		var prefix = codes[1] + codes[0];
		frappe.call({
			method: "frappe.client.get_list",
			args: {
				doctype: "Item",
				filters: { item_code: ["like", prefix + "%"] },
				fields: ["item_code"],
				limit_page_length: 0
			},
			callback: function (res) {
				var max = 0;
				(res.message || []).forEach(function (row) {
					var tail = String(row.item_code).slice(prefix.length);
					if (/^\d+$/.test(tail)) max = Math.max(max, parseInt(tail, 10));
				});
				var next = prefix + String(max + 1).padStart(4, "0");
				frm.set_value("item_code", next);
				frappe.show_alert({ message: "كود السلعة: " + next, indicator: "green" });
			}
		});
	}
}

frappe.ui.form.on("Item", {
	item_group: function (frm) { shrh_build_code(frm); },
	refresh: function (frm) { if (frm.is_new()) shrh_build_code(frm); }
});
