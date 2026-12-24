frappe.ui.form.on("Database Restore", {
    refresh(frm) {
        if (frm.is_new()) return;

        const start = () => start_restore_ui(frm);
        frm.add_custom_button(__("ابدأ الاسترجاع"), start).addClass("btn-primary");
        frm.page.set_primary_action(__("ابدأ الاسترجاع"), start);

        if (frm.doc.status === "قيد الانتظار" || frm.doc.status === "جاري") {
            setTimeout(() => frm.reload_doc(), 5000);
        }
    },
});

function start_restore_ui(frm) {
    // إشارة فورية إن الضغط وصل، حتى لو حصلت مشكلة بعد كده
    frappe.show_alert({ message: __("بدأنا تنفيذ الطلب…"), indicator: "blue" });

    frappe.confirm(
        __("الاسترجاع بيمسح الداتابيز الحالية ويحط النسخة مكانها. هنعمل نسخة أمان الأول. نكمل؟"),
        () => {
            frappe.dom.freeze(__("بجهّز الطلب…"));
            frappe
                .xcall(
                    "restore_app.restore_app.doctype.database_restore.database_restore.enqueue_restore",
                    { docname: frm.doc.name }
                )
                .then(() => {
                    frappe.show_alert(
                        { message: __("الاسترجاع بدأ — تابع الحالة في السجل"), indicator: "green" },
                        7
                    );
                })
                .catch((err) => {
                    const msg =
                        (err && (err.message || err._server_messages)) ||
                        __("مش قادر أبدأ الاسترجاع — شوف لوج السيرفر");
                    frappe.msgprint({
                        title: __("الاسترجاع ما بدأش"),
                        message: msg,
                        indicator: "red",
                    });
                })
                .finally(() => {
                    frappe.dom.unfreeze();
                    frm.reload_doc();
                });
        },
        () => {
            frappe.show_alert({ message: __("اتلغى"), indicator: "gray" });
        }
    );
}
