// The settlement dialog: what came back, per item. The shortage and the overage
// are worked out from the stock ledger and the shelf, and posted by the server.
frappe.ui.form.on("Rep Custody", {
	refresh(frm) {
		if (frm.doc.docstatus === 1 && !frm.doc.settled) {
			frm.add_custom_button(__("تسوية العهدة"), () => open_settlement(frm)).addClass("btn-primary");
		}
		["load_stock_entry", "return_stock_entry", "shortage_stock_entry", "overage_stock_entry"].forEach(
			(field) => {
				if (frm.doc[field]) {
					frm.add_custom_button(frm.doc[field], () =>
						frappe.set_route("Form", "Stock Entry", frm.doc[field]), __("حركات المخزن"));
				}
			}
		);
	},
});

function open_settlement(frm) {
	frappe.call({
		method: "shipping_custody.custody.get_state",
		args: { custody: frm.doc.name },
		freeze: true,
		callback: (r) => {
			const rows = r.message || [];
			if (!rows.length) {
				frappe.msgprint(__("مفيش أصناف في العهدة."));
				return;
			}
			const fields = rows.map((row) => ({
				fieldname: row.item_code,
				fieldtype: "Float",
				label: __("{0}: محمّل {1} · مباع {2} · على الرف {3}", [
					row.item_name || row.item_code,
					row.loaded,
					row.sold,
					row.on_hand,
				]),
				default: Math.max(row.on_hand, 0),
			}));
			fields.push({
				fieldname: "sb_auto",
				fieldtype: "Section Break",
				label: __("العجز والزيادة = المحمّل ناقص المباع ناقص المرتجع، وبيتسجلوا لوحدهم"),
			});
			frappe.prompt(
				fields,
				(values) => {
					frappe.call({
						method: "shipping_custody.custody.settle",
						args: { custody: frm.doc.name, returned: values },
						freeze: true,
						callback: (res) => {
							frappe.show_alert({
								message: __("اتسوّت: مرتجع {0} · عجز {1} · زيادة {2}", [
									res.message.returned,
									res.message.shortage,
									res.message.overage,
								]),
								indicator: "green",
							});
							frm.reload_doc();
						},
					});
				},
				__("كميات المرتجع"),
				__("تسوية")
			);
		},
	});
}
