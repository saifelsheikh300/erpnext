frappe.ui.form.on("Database Restore", {
    refresh(frm) {
        if (frm.is_new()) return;
        frm.add_custom_button(__("ابدأ الاسترجاع"), () => {
            frappe.confirm(
                __("الاسترجاع بيمسح الداتابيز الحالية ويحط النسخة مكانها. هنعمل نسخة أمان الأول. نكمل؟"),
                () => {
                    frappe.call({
                        method: "restore_app.restore_app.doctype.database_restore.database_restore.enqueue_restore",
                        args: { docname: frm.doc.name },
                        callback: () => {
                            frappe.show_alert({ message: __("الاسترجاع بدأ"), indicator: "orange" });
                            setTimeout(() => frm.reload_doc(), 3000);
                        },
                    });
                }
            );
        }).addClass("btn-primary");
        if (frm.doc.status === "جاري") {
            setTimeout(() => frm.reload_doc(), 5000);
        }
    },
});
