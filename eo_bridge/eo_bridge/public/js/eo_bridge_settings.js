frappe.ui.form.on("EO Bridge Settings", {
	sync_now: function (frm) {
		frm.call({
			method: "eo_bridge.stock_sync.sync_now",
			btn: frm.fields_dict.sync_now.$input,
			callback: function () {
				frappe.show_alert({ message: __("المزامنة بدأت في الخلفية"), indicator: "green" });
				setTimeout(function () {
					frm.reload_doc();
				}, 5000);
			},
		});
	},

	refresh: function (frm) {
		if (frm.doc.last_error) {
			frm.dashboard.set_headline(
				__("آخر محاولة فشلت: ") + frm.doc.last_error,
				"red"
			);
		} else if (frm.doc.last_success_at) {
			frm.dashboard.set_headline(
				__("آخر مزامنة ناجحة: ") + frm.doc.last_success_at,
				"green"
			);
		}
	},
});
