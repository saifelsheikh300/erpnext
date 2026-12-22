// The buttons of the cheque lifecycle. The server owns every rule: each button
// calls a whitelisted method on the document, the method refuses a step the
// status does not allow, and nothing is written from the browser.

const CHEQUE_ACTIONS = __("إجراءات الشيك");
const OPEN_STATUSES = ["Received", "Under Collection"];

frappe.ui.form.on("Cheque", {
	direction(frm) {
		const incoming = frm.doc.direction !== "Outgoing";
		frm.set_value("party_type", incoming ? "Customer" : "Supplier");
		frm.set_value("party", "");
		frm.set_value("naming_series", incoming ? "CHQ-IN-.YYYY.-" : "CHQ-OUT-.YYYY.-");
	},

	refresh(frm) {
		if (frm.doc.docstatus !== 1) {
			return;
		}
		const status = frm.doc.status;

		if (OPEN_STATUSES.includes(status)) {
			frm.add_custom_button(
				__("تحت التحصيل"),
				() => {
					frappe.prompt(
						[
							{
								fieldname: "collection_date",
								fieldtype: "Date",
								label: __("تاريخ التسليم للبنك"),
								default: frappe.datetime.get_today(),
								reqd: 1,
							},
						],
						(values) =>
							frm
								.call({
									method: "mark_under_collection",
									args: { collection_date: values.collection_date },
									freeze: true,
								})
								.then(() => frm.reload_doc()),
						__("الشيك راح البنك"),
						__("تأكيد")
					);
				},
				CHEQUE_ACTIONS
			);

			frm.add_custom_button(
				__("تحصيل"),
				() => {
					frappe.prompt(
						[
							{
								fieldname: "collection_date",
								fieldtype: "Date",
								label: __("تاريخ التحصيل"),
								default: frappe.datetime.get_today(),
								reqd: 1,
							},
						],
						(values) =>
							frm
								.call({
									method: "collect",
									args: { collection_date: values.collection_date },
									freeze: true,
								})
								.then(() => frm.reload_doc()),
						__("الفلوس وصلت — هيتعمل Payment Entry"),
						__("تحصيل")
					);
				},
				CHEQUE_ACTIONS
			);
		}

		if (["Received", "Under Collection", "Collected"].includes(status)) {
			frm.add_custom_button(
				__("مرتجع"),
				() => {
					frappe.prompt(
						[
							{
								fieldname: "return_date",
								fieldtype: "Date",
								label: __("تاريخ الارتجاع"),
								default: frappe.datetime.get_today(),
								reqd: 1,
							},
							{
								fieldname: "reason",
								fieldtype: "Small Text",
								label: __("سبب الارتجاع"),
							},
							{
								fieldname: "fees",
								fieldtype: "Currency",
								label: __("رسوم الارتجاع"),
								default: 0,
								description: __("لو البنك خد رسوم على الشيك المرتجع، اكتبها هنا."),
							},
						],
						(values) =>
							frm
								.call({
									method: "mark_returned",
									args: {
										return_date: values.return_date,
										reason: values.reason,
										fees: values.fees,
									},
									freeze: true,
								})
								.then(() => frm.reload_doc()),
						__("الشيك ارتجع"),
						__("تأكيد")
					);
				},
				CHEQUE_ACTIONS
			);
		}

		if (frm.doc.payment_entry) {
			frm.add_custom_button(
				__("Payment Entry"),
				() => frappe.set_route("Form", "Payment Entry", frm.doc.payment_entry),
				__("افتح")
			);
		}
	},
});
