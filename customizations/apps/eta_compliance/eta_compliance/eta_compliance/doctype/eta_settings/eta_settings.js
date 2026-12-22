frappe.ui.form.on("ETA Settings", {
	test_connection(frm) {
		frappe.call({
			method: "eta_compliance.api.test_connection",
			freeze: true,
			freeze_message: __("بنسجّل الدخول لـ ETA..."),
			callback(r) {
				if (r.message && r.message.ok) {
					frappe.show_alert({
						message: __("تمام، ETA ردّت. البيئة: {0}", [r.message.environment]),
						indicator: "green",
					});
				}
			},
		});
	},
});
