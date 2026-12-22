// صفحة «دليل التكامل للمبرمج» — بتحمّل المحتوى من plex_theme.guide.get_html
frappe.ui.form.on("Integration Guide", {
	refresh(frm) {
		frm.disable_save();
		frm.page.set_title(__("دليل التكامل للمبرمج"));
		const $box = frm.fields_dict.guide_html && frm.fields_dict.guide_html.$wrapper;
		if (!$box) return;
		$box.html('<div class="text-muted" style="padding:1rem">بيتحمّل…</div>');
		frappe.call({
			method: "plex_theme.guide.get_html",
			callback(r) {
				const msg = r.message || {};
				if (msg.html) {
					$box.html(msg.html);
				} else {
					$box.html('<div class="text-danger" style="padding:1rem">' +
						frappe.utils.escape_html(msg.error || "مفيش محتوى") + "</div>");
				}
			},
			error(r) {
				$box.html('<div class="text-danger" style="padding:1rem">تعذّر تحميل الدليل</div>');
			}
		});
	}
});
