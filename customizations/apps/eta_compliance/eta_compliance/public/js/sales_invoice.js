// ETA buttons and status strip on Sales Invoice.
// Same code in sales_invoice.js and pos_invoice.js: doctype_js loads one file
// per form, so each form carries its own copy of the small helpers.
(function () {
	frappe.ui.form.on("Sales Invoice", {
		refresh(frm) {
			eta_buttons(frm);
		},
	});

	const STATUS_COLOURS = {
		Submitted: "orange",
		Valid: "green",
		Invalid: "red",
		Rejected: "red",
		Cancelled: "gray",
		"Not sent": "gray",
	};

	function eta_buttons(frm) {
		if (frm.doc.docstatus !== 1) return;

		const status = frm.doc.eta_status || "Not sent";
		frm.dashboard.add_indicator(__("ETA: {0}", [status]), STATUS_COLOURS[status] || "gray");

		if (!frm.doc.eta_uuid) {
			frm.add_custom_button(__("إرسال للفاتورة الإلكترونية"), () => send_to_eta(frm), __("ETA"));
		} else {
			frm.add_custom_button(__("تحديث الحالة من ETA"), () => refresh_eta_status(frm), __("ETA"));
			if (status !== "Cancelled") {
				frm.add_custom_button(__("إلغاء عند ETA"), () => cancel_at_eta(frm), __("ETA"));
			}
		}

		if (frm.doc.eta_last_error) {
			frm.dashboard.add_comment(frm.doc.eta_last_error, "red", true);
		}
	}

	function send_to_eta(frm) {
		frappe.call({
			method: "eta_compliance.api.send_invoice",
			args: { doctype: frm.doctype, name: frm.docname },
			freeze: true,
			freeze_message: __("بنوقّع الفاتورة ونبعتها لمصلحة الضرائب..."),
			callback(r) {
				if (r.message && r.message.ok) {
					frappe.show_alert({
						message: __("اتبعتت. UUID: {0}", [r.message.uuid]),
						indicator: "green",
					});
					frm.reload_doc();
				}
			},
		});
	}

	function refresh_eta_status(frm) {
		frappe.call({
			method: "eta_compliance.api.check_status",
			args: { doctype: frm.doctype, name: frm.docname },
			freeze: true,
			callback(r) {
				if (r.message && r.message.ok) {
					frappe.show_alert({ message: __("حالة ETA: {0}", [r.message.status]), indicator: "blue" });
					frm.reload_doc();
				}
			},
		});
	}

	function cancel_at_eta(frm) {
		frappe.prompt(
			[{ fieldname: "reason", fieldtype: "Data", label: __("سبب الإلغاء"), reqd: 1 }],
			(values) => {
				frappe.call({
					method: "eta_compliance.api.cancel_document",
					args: { doctype: frm.doctype, name: frm.docname, reason: values.reason },
					freeze: true,
					callback(r) {
						if (r.message && r.message.ok) {
							frappe.show_alert({ message: __("اتلغت عند ETA."), indicator: "orange" });
							frm.reload_doc();
						}
					},
				});
			},
			__("إلغاء المستند عند ETA"),
			__("إلغاء")
		);
	}
})();
