// Buttons for the two things a shipment moves to after it is submitted.
frappe.ui.form.on("Shipment", {
	refresh(frm) {
		if (frm.doc.docstatus === 1 && !["Delivered", "Returned", "Cancelled"].includes(frm.doc.status)) {
			frm.add_custom_button(__("تم التسليم"), () => set_status(frm, "Delivered"), __("الحالة"));
			frm.add_custom_button(__("مرتجع"), () => set_status(frm, "Returned"), __("الحالة"));
		}
		if (frm.doc.journal_entry) {
			frm.add_custom_button(frm.doc.journal_entry, () =>
				frappe.set_route("Form", "Journal Entry", frm.doc.journal_entry), __("القيود"));
		}
		if (frm.doc.settlement) {
			frm.add_custom_button(frm.doc.settlement, () =>
				frappe.set_route("Form", "Shipping Settlement", frm.doc.settlement), __("القيود"));
		}
		if (frm.doc.reference_name) {
			frm.add_custom_button(frm.doc.reference_name, () =>
				frappe.set_route("Form", frm.doc.reference_doctype, frm.doc.reference_name), __("المستند"));
		}
	},
});

function set_status(frm, status) {
	frappe.call({
		method: "shipping_custody.shipping.set_status",
		args: { name: frm.doc.name, status: status },
		freeze: true,
		callback: () => frm.reload_doc(),
	});
}
