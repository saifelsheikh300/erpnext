// Two buttons: read the period's profit from the ledger, and show the split
// before it is submitted. The split itself is computed on the server, on save.

frappe.ui.form.on("Profit Distribution", {
	refresh(frm) {
		if (frm.doc.docstatus !== 0) {
			return;
		}
		frm.add_custom_button(__("احسب من دفتر الأستاذ"), () => {
			frm.call({ method: "compute_profit", freeze: true }).then((result) => {
				if (result && result.message) {
					frm.set_value("net_profit", result.message.net_profit);
					frm.set_value("distributed_amount", result.message.net_profit);
				}
				frm.reload_doc();
			});
		});
	},

	profit_source(frm) {
		frm.set_df_property("net_profit", "read_only", frm.doc.profit_source !== "Manual");
	},
});
