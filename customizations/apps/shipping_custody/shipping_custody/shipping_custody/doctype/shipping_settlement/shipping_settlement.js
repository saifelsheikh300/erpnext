// The button that fills the settlement from the shipments nobody paid for yet.
frappe.ui.form.on("Shipping Settlement", {
	fetch_shipments(frm) {
		if (!frm.doc.shipping_company || !frm.doc.from_date || !frm.doc.to_date) {
			frappe.msgprint(__("حدد شركة الشحن والفترة الأول."));
			return;
		}
		frappe.call({
			method: "shipping_custody.settlement.fetch_shipments",
			args: { name: frm.doc.name },
			freeze: true,
			callback: (r) => {
				frappe.show_alert({
					message: __("اتضاف {0} شحنة بإجمالي {1}", [r.message.added, r.message.total]),
					indicator: "green",
				});
				frm.reload_doc();
			},
		});
	},
	refresh(frm) {
		if (frm.doc.payment_entry) {
			frm.add_custom_button(frm.doc.payment_entry, () =>
				frappe.set_route("Form", "Payment Entry", frm.doc.payment_entry), __("القيود"));
		}
	},
});
