// صفحة «النسخ الاحتياطي والاسترجاع» — بتفتح كصفحة قراءة نضيفة، مش كفورم.
// المحتوى بيتحمّل من plex_theme.guide.get_backup_html.
frappe.ui.form.on("Backup Guide", {
	refresh(frm) {
		frm.disable_save();
		frm.page.set_title(__("النسخ الاحتياطي والاسترجاع"));

		// 1) نخفي شريط الفورم اليمين من الـAPI نفسه (مش CSS بس)
		if (frm.sidebar && frm.sidebar.wrapper) {
			frm.sidebar.wrapper.hide();
		}
		frm.page.wrapper.addClass("ig-page");
		frm.page.wrapper.find(".layout-side-section").hide();

		// 2) نوسّع المحتوى على العرض كله
		if (!$("#ig-page-style").length) {
			$(
				`<style id="ig-page-style">
					.ig-page .layout-side-section,
					.ig-page .form-sidebar,
					.ig-page .list-sidebar { display: none !important; }
					.ig-page .layout-main-section-wrapper {
						width: 100% !important;
						max-width: 100% !important;
						flex: 0 0 100% !important;
					}
					.ig-page .layout-main-section { border: none !important; }
					.ig-page .form-footer,
					.ig-page .form-timeline,
					.ig-page .comment-box,
					.ig-page .form-dashboard,
					.ig-page .form-inner-toolbar { display: none !important; }
					.ig-page .form-layout { border: none !important; }
					.ig-page .std-form-layout > .form-layout > .form-page { padding: 0 !important; }
				</style>`
			).appendTo("head");
		}
		if (frm.page.clear_actions) frm.page.clear_actions();

		const $box = frm.fields_dict.guide_html && frm.fields_dict.guide_html.$wrapper;
		if (!$box) return;
		$box.html('<div class="text-muted" style="padding:1rem">بيتحمّل…</div>');
		frappe.call({
			method: "plex_theme.guide.get_backup_html",
			callback(r) {
				const msg = r.message || {};
				if (msg.html) {
					$box.html(msg.html);
				} else {
					$box.html(
						'<div class="text-danger" style="padding:1rem">' +
							frappe.utils.escape_html(msg.error || "مفيش محتوى") +
							"</div>"
					);
				}
			},
			error() {
				$box.html('<div class="text-danger" style="padding:1rem">تعذّر تحميل الدليل</div>');
			},
		});
	},
});
