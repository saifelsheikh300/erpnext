frappe.ui.form.on("EasyOrders Settings", {
	refresh(frm) {
		frm.add_custom_button(__("اختبر الاتصال"), () => {
			frappe.call({
				method: "easyorders_bridge.api.test_connection",
				freeze: true,
				freeze_message: __("بنسأل EasyOrders…"),
				callback: (response) => {
					const result = response.message || {};
					frappe.msgprint({
						title: __("تمام"),
						message: __("EasyOrders ردّت. عدد الطلبات في أول صفحة: {0}", [result.orders_seen || 0]),
						indicator: "green",
					});
				},
			});
		});
		frm.add_custom_button(__("ابعت المخزون الآن"), () => {
			frappe.call({
				method: "easyorders_bridge.api.push_stock_now",
				freeze: true,
				callback: (response) => {
					frappe.msgprint(__("اتدفع {0} صنف.", [(response.message || {}).pushed || 0]));
				},
			});
		});
	},
	connect_easyorders(frm) {
		window.open("/api/method/easyorders_bridge.api.start_oauth", "_blank");
	},
});
