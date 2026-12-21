// زر «خطوات تفعيل جوجل درايف» في صفحة Google Drive وصفحة Google Settings.
// الـ redirect URI اللي Frappe بتبعته لجوجل هو site-url + CALLBACK_METHOD،
// والمسار بيتقرأ من frappe نفسه وقت الضغط على الزر — مش قيمة مكتوبة بالإيد.

frappe.provide("easyorders_bridge.steps");

frappe.ui.form.on("Google Drive", {
	refresh(frm) {
		easyorders_bridge.steps.add_button(frm);
	},
});

frappe.ui.form.on("Google Settings", {
	refresh(frm) {
		easyorders_bridge.steps.add_button(frm);
	},
});

frappe.eo_drive_steps = [
	{
		title: "١) اعمل مشروع في Google Cloud",
		where: "Google Cloud Console ← New Project",
		link: "https://console.cloud.google.com/projectcreate",
		link_label: "افتح صفحة إنشاء مشروع",
		what: "اسم المشروع أي حاجة (مثلاً ERPNext). اضغط Create، واستنى لحد ما يخلص، واختار المشروع الجديد من القايمة اللي فوق — كل الخطوات الجاية لازم تبقى جوه نفس المشروع.",
	},
	{
		title: "٢) فعّل Google Drive API",
		where: "APIs & Services ← Library ← Google Drive API",
		link: "https://console.cloud.google.com/apis/library/drive.googleapis.com",
		link_label: "افتح صفحة Google Drive API",
		what: "اتأكد إن اسم المشروع فوق هو الصح، واضغط Enable. لو الزرار مكتوب عليه Manage يبقى مفعّل خلاص.",
	},
	{
		title: "٣) شاشة الموافقة (OAuth consent screen)",
		where: "APIs & Services ← OAuth consent screen",
		link: "https://console.cloud.google.com/apis/credentials/consent",
		link_label: "افتح شاشة الموافقة",
		what: "اختار External (لو الإيميل جيميل عادي) أو Internal (لو الإيميل جوه Google Workspace لشركة). اكتب اسم التطبيق وإيميل الدعم، وحط إيميلك في Test users. من غير ما تضيف إيميلك كـ Test user، جوجل هترفض الدخول وتقول Access blocked.",
		warn: "طول ما التطبيق في وضع Testing، صلاحية الـ refresh token سبعة أيام بس وبعدها يموت والنسخ بيقف. لو عايزه يفضل شغال: Publish app أو استخدم Internal.",
	},
	{
		title: "٤) اعمل OAuth Client نوعه Desktop app",
		where: "APIs & Services ← Credentials ← Create credentials ← OAuth client ID",
		link: "https://console.cloud.google.com/apis/credentials",
		link_label: "افتح صفحة Credentials",
		what: "Application type: Desktop app. مع Desktop app مش محتاج تضيف Authorized redirect URI خالص — جوجل بتقبله زي ما هو. جوجل هتعرض Client ID و Client Secret — انسخهم للخطوة اللي بعدها.",
		redirect: true,
	},
	{
		title: "٥) حط المفاتيح في Google Settings",
		where: "Google Settings في ERPNext",
		link: "/app/google-settings",
		link_label: "افتح Google Settings",
		what: "الصق Client ID و Client Secret، وعلّم Enable، واحفظ. المفاتيح بتتخزن في الموقع نفسه، مش في أي ملف في الريبو.",
	},
	{
		title: "٦) ظبط النسخ الاحتياطي في صفحة Google Drive",
		where: "Google Drive في ERPNext",
		link: "/app/google-drive",
		link_label: "افتح صفحة Google Drive",
		what: "اكتب اسم المجلد (Backup Folder Name)، واختار التكرار (Frequency: Daily أو Weekly)، وحط إيميل الإشعارات، وعلّم Enable و File Backup، واحفظ. بعد الحفظ اضغط زر «Authorize Google Drive Access» ووافق بحساب جوجل اللي عايز النسخ تروح على درايفه.",
	},
	{
		title: "٧) اتأكد إنه شغال فعلاً",
		where: "نفس صفحة Google Drive + الدرايف",
		what: "بعد الموافقة، حقل Last Backup On بيتكتب فيه وقت آخر نسخة. وفي الدرايف هتلاقي مجلد بالاسم اللي كتبته، جواه ملفات النسخة. لو عايز تجرب على طول من غير ما تستنى الميعاد، شغّل الأمر اللي تحت.",
		command: "bench --site <اسم-الموقع> execute frappe.integrations.doctype.google_drive.google_drive.take_backup",
	},
	{
		title: "أخطاء شائعة وحلّها",
		where: "",
		what:
			"• redirect_uri_mismatch: العنوان المسجل في جوجل مش مطابق اللي الموقع بيبعته. انسخ العنوان من الخطوة ٤ تاني، وخد بالك من http/https والبورت وآخر / — ولازم يكون عنوان الموقع العام اللي بتفتحه فعلاً." +
			"<br>• Access blocked / Error 403: access_denied: الإيميل مش مضاف في Test users، أو التطبيق External ومش منشور." +
			"<br>• invalid_grant أو النسخ وقف بعد أسبوع: التطبيق في وضع Testing والـ refresh token مات (٧ أيام). اعمل Publish أو استخدم Internal." +
			"<br>• «Click on Authorize Google Drive Access to generate Refresh Token»: لسه مضغطتش زر الموافقة بعد ما حفظت." +
			"<br>• المجلد مش بيتعمل: غيّرت اسم المجلد بعد الربط؟ احفظ تاني — Frappe بيصفّر معرّف المجلد ويعمل واحد جديد.",
	},
];

easyorders_bridge.steps.add_button = function (frm) {
	// Frappe clears custom buttons on every refresh, so this is added each time.
	frm.add_custom_button(__("خطوات تفعيل جوجل درايف"), () => {
		easyorders_bridge.steps.open(frm);
	});
};

easyorders_bridge.steps.open = function (frm) {
	frappe.call({
		method: "easyorders_bridge.api.google_drive_redirect_uri",
		callback(r) {
			const info = r.message || {};
			const dialog = new frappe.ui.Dialog({
				title: __("خطوات تفعيل جوجل درايف — خطوة بخطوة"),
				size: "extra-large",
				fields: [{ fieldtype: "HTML", fieldname: "steps_html" }],
				primary_action_label: __("تمام"),
				primary_action() {
					dialog.hide();
				},
			});
			dialog.fields_dict.steps_html.$wrapper.html(easyorders_bridge.steps.html(info));
			dialog.show();
			dialog.$wrapper.on("click", ".eo-copy", () => {
				frappe.utils.copy_to_clipboard(info.redirect_uri || "");
				frappe.show_alert({ message: __("اتنسخ"), indicator: "green" });
			});
		},
	});
};

easyorders_bridge.steps.html = function (info) {
	const esc = frappe.utils.escape_html;
	const redirect = info.redirect_uri || "";
	const rows = frappe.eo_drive_steps
		.map((step) => {
			let extra = "";
			if (step.redirect) {
				extra +=
					'<div style="margin:8px 0;padding:10px;background:var(--control-bg);border-radius:8px;direction:ltr;text-align:left;">' +
					'<code style="font-size:12px;word-break:break-all;">' + esc(redirect) + "</code>" +
					'<button class="btn btn-xs btn-default eo-copy" style="margin-top:6px;">نسخ</button>' +
					'<div style="margin-top:6px;font-size:12px;color:#b45309;">Note: a public host must use https. Google rejects http for any non-localhost redirect URI.</div>' +
					"</div>";
			}
			if (step.command) {
				extra +=
					'<div style="margin:8px 0;padding:10px;background:var(--control-bg);border-radius:8px;direction:ltr;text-align:left;">' +
					'<code style="font-size:12px;word-break:break-all;">' + esc(step.command) + "</code>" +
					"</div>";
			}
			if (step.warn) {
				extra += '<div style="margin:6px 0;color:var(--orange-600);">⚠ ' + esc(step.warn) + "</div>";
			}
			const link = step.link
				? '<a href="' + esc(step.link) + '" target="_blank" rel="noopener" class="btn btn-xs btn-default" style="margin-inline-start:8px;">' +
				  esc(step.link_label || "افتح الصفحة") + "</a>"
				: "";
			return (
				'<div style="margin-bottom:16px;padding-bottom:14px;border-bottom:1px solid var(--border-color);">' +
				'<div style="font-weight:600;font-size:14px;margin-bottom:2px;">' + esc(step.title) + link + "</div>" +
				(step.where
					? '<div style="color:var(--text-muted);font-size:12px;margin-bottom:6px;">' + esc(step.where) + "</div>"
					: "") +
				'<div style="line-height:1.8;">' + step.what + "</div>" +
				extra +
				"</div>"
			);
		})
		.join("");

	return (
		'<div style="direction:rtl;text-align:right;">' +
		'<div style="margin-bottom:12px;padding:10px;border:1px solid var(--border-color);border-radius:8px;">' +
		'<div style="font-weight:600;margin-bottom:4px;">العنوان اللي هتحتاجه في جوجل</div>' +
		'<div style="font-size:12px;color:var(--text-muted);margin-bottom:6px;">ده الـ Authorized redirect URI اللي الموقع بيبعته فعلاً لجوجل — اتقرأ من كود frappe على السيرفر ده:</div>' +
		'<div style="direction:ltr;text-align:left;word-break:break-all;background:var(--control-bg);padding:8px;border-radius:6px;">' +
		'<code style="font-size:12px;">' + esc(redirect) + "</code>" +
		'<button class="btn btn-xs btn-default eo-copy" style="margin-top:6px;">نسخ</button>' +
		"</div></div>" +
		'<div style="margin:6px 0 12px;color:#b45309;font-size:12px;">Note: a public host must use https. Google rejects http for any non-localhost redirect URI.</div>' +
		rows +
		'<div style="font-size:12px;color:var(--text-muted);">الخطوات كاملة مكتوبة كمان في <code>SETUP.md</code> قسم ٨.</div>' +
		"</div>"
	);
};
