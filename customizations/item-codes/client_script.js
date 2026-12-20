// Item code preview: hierarchical (main 2 + sub 2 + serial 4) or plain serial, mode from Stock Settings
function shrh_plain_code(frm) {
  frappe.call({
    method: "frappe.client.get_list",
    args: { doctype: "Item", filters: { item_code: ["like", "0%"] }, fields: ["item_code"], limit_page_length: 0 },
    callback: function (l) {
      var max = 0;
      (l.message || []).forEach(function (it) {
        var c = String(it.item_code);
        if (/^\d{4}$/.test(c)) { var n = parseInt(c, 10); if (n > max) max = n; }
      });
      var code = String(max + 1).padStart(4, "0");
      frm.set_value("item_code", code);
      frappe.show_alert({ message: "كود السلعة: " + code, indicator: "green" });
    }
  });
}
function shrh_preview_code(frm) {
  if (!frm.is_new() || frm.doc.item_code) return;
  frappe.call({
    method: "frappe.client.get_single_value",
    args: { doctype: "Stock Settings", field: "custom_item_code_mode" },
    callback: function (m) {
      if ((m.message || "Hierarchical") === "Plain") { shrh_plain_code(frm); return; }
      if (!frm.doc.item_group) return;
      frappe.call({
        method: "frappe.client.get_value",
        args: { doctype: "Item Group", filters: { name: frm.doc.item_group }, fieldname: ["custom_item_group_code", "parent_item_group"] },
        callback: function (r) {
          var d = r.message || {};
          var sub = d.custom_item_group_code;
          if (!sub) return;
          var parent = d.parent_item_group;
          var finish = function (main) {
            var prefix = (main || "01") + sub;
            frappe.call({
              method: "frappe.client.get_list",
              args: { doctype: "Item", filters: { item_code: ["like", prefix + "%"] }, fields: ["item_code"], limit_page_length: 0 },
              callback: function (l) {
                var max = 0;
                (l.message || []).forEach(function (it) {
                  var t = String(it.item_code).slice(prefix.length);
                  if (/^\d+$/.test(t)) { var n = parseInt(t, 10); if (n > max) max = n; }
                });
                var code = prefix + String(max + 1).padStart(4, "0");
                frm.set_value("item_code", code);
                frappe.show_alert({ message: "كود السلعة: " + code, indicator: "green" });
              }
            });
          };
          if (parent) {
            frappe.call({
              method: "frappe.client.get_value",
              args: { doctype: "Item Group", filters: { name: parent }, fieldname: "custom_item_group_code" },
              callback: function (p) { finish((p.message || {}).custom_item_group_code); }
            });
          } else { finish(null); }
        }
      });
    }
  });
}
frappe.ui.form.on("Item", {
  item_group: function (frm) { shrh_preview_code(frm); },
  refresh: function (frm) { shrh_preview_code(frm); }
});
