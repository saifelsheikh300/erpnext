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
		if (!frm.doc.sync_enabled) {
			return;
		}
		frm.call({
			method: "eo_bridge.stock_sync.health",
			callback: function (r) {
				const h = r.message || {};

				// أصناف فاشلة لسه مستنية إعادة محاولة: أهم من آخر محاولة، لأنها بتقول
				// إن المشكلة لسه موجودة حتى لو آخر مزامنة نجحت في حاجة تانية.
				if (h.pending_retries) {
					frm.dashboard.set_headline(
						__("فيه ") +
							h.pending_retries +
							__(" صنف فاشل مستني إعادة محاولة") +
							(h.last_error ? " — " + h.last_error : ""),
						"red"
					);
					return;
				}

				if (h.stale) {
					frm.dashboard.set_headline(
						__(
							"المزامنة مفعّلة ومفيش تشغيل من فترة — اتأكد إن الـscheduler والـworker شغالين (bench enable-scheduler + bench start)"
						),
						"red"
					);
				} else if (h.last_error) {
					frm.dashboard.set_headline(__("آخر محاولة فشلت: ") + h.last_error, "orange");
				} else if (h.last_success_at) {
					frm.dashboard.set_headline(__("آخر مزامنة ناجحة: ") + h.last_success_at, "green");
				}
			},
		});
	},
});
