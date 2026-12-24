frappe.pages["restore_backups_legacy"].on_page_load = function (wrapper) {
    const page = frappe.ui.make_app_page({
        parent: wrapper,
        title: "النسخ الاحتياطية",
        single_column: true,
    });

    const btn = page.add_inner_button("استيراد نسخة احتياطية", () => {
        frappe.new_doc("Database Restore");
    });
    btn.removeClass("btn-default").addClass("btn-primary");

    $(page.body).html(`
        <div style="padding:16px 4px; max-width:720px; line-height:1.9;">
            <p><b>استيراد نسخة احتياطية</b> بيرجّع نسخة كاملة (داتابيز + مرفقات) على السايت ده.</p>
            <p>قبل ما يرجّع، التطبيق بيعمل <b>نسخة أمان</b> من الوضع الحالي، ولو الاسترجاع فشل بيرجّع نسخة الأمان تلقائيًا.</p>
            <p>دوس الزرار اللي فوق، وارفع ملف <code>*-database.sql.gz</code> (ومعاه ملفات المرفقات لو عندك).</p>
        </div>
    `);

    page.add_inner_button("كل عمليات الاسترجاع", () => {
        frappe.set_route("List", "Database Restore");
    });
};
