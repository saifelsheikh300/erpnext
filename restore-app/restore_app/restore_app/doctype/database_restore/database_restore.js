const RUNNING_TEXT = __("جاري الاسترجاع… متعملش تحديث للصفحة");

frappe.ui.form.on("Database Restore", {
    refresh(frm) {
        if (frm.is_new()) return;

        const start = () => start_restore_ui(frm);
        frm.add_custom_button(__("ابدأ الاسترجاع"), start).addClass("btn-primary");
        frm.page.set_primary_action(__("ابدأ الاسترجاع"), start);

        // ممنوع أي reload للفورم أثناء الاسترجاع: الداتابيز بتتبدّل تحت والصفحة
        // بتطلع مودال خطأ أحمر (tabSingles doesn't exist) في وش المستخدم.
        if (frm.doc.status === "جاري" || frm.doc.status === "قيد الانتظار") {
            show_running_banner(frm);
            watch_status(frm);
        }
    },
});

function show_running_banner(frm) {
    frm.dashboard.clear_headline();
    frm.dashboard.set_headline(`<span class="indicator-pill orange">${RUNNING_TEXT}</span>`);
}

function start_restore_ui(frm) {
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
                        { message: __("الاسترجاع بدأ — سيب الصفحة زي ما هي"), indicator: "green" },
                        7
                    );
                    frappe.dom.unfreeze();
                    show_running_banner(frm);
                    watch_status(frm);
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
                });
        },
        () => {
            frappe.show_alert({ message: __("اتلغى"), indicator: "gray" });
        }
    );
}

// poll هادي: أي خطأ أثناء تبديل الداتابيز بيتبلع بصمت، ومفيش reload للفورم
// غير لما الحالة توصل لحالة نهائية.
function watch_status(frm) {
    if (frm.__eo_restore_watch) return;
    frm.__eo_restore_watch = true;

    const tick = () => {
        frappe.db
            .get_value("Database Restore", frm.doc.name, "status")
            .then((r) => {
                const status = r && r.message && r.message.status;
                if (status === "نجح" || status === "فشل" || status === "الملف غير صالح") {
                    frm.__eo_restore_watch = false;
                    frappe.show_alert(
                        {
                            message:
                                status === "نجح"
                                    ? __("الاسترجاع خلص بنجاح")
                                    : __("الاسترجاع خلص بحالة: ") + status,
                            indicator: status === "نجح" ? "green" : "red",
                        },
                        10
                    );
                    frm.reload_doc();
                    return;
                }
                setTimeout(tick, 15000);
            })
            .catch(() => {
                // الداتابيز بتتبدّل — نتجاهل الخطأ ونحاول تاني بهدوء
                setTimeout(tick, 15000);
            });
    };

    setTimeout(tick, 15000);
}
