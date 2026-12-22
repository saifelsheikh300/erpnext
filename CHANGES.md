# التعديلات فوق كود ERPNext

الريبو ده مش نسخة من كود ERPNext — هو طريقة تشغيله (frappe_docker) + التعديلات بتاعتنا فوقه.

**القاعدة:** مفيش تعديل بيتعمل جوه كود `frappe` أو `erpnext` نفسه. كل تعديل بيتحط في **app منفصل** اسمه `erpnext_custom`، وبيتبني في الـimage معاهم. كده أي تحديث من Frappe بيمشي من غير ما يمسح شغلنا.

## الحالة دلوقتي

مفيش كود مكتوب لسه. ده هيكل التعديلات اللي اتفقنا عليها، وكل واحدة بتتكتب هنا قبل ما تتنفذ.

## 1. الواجهة العربية

ERPNext v15 فيه ترجمة عربية جاهزة، بس ناقصة في حتت (شاشات، رسائل، تقارير). اللي هنعمله:

- ترجمة الحقول والشاشات الناقصة
- ضبط اتجاه الواجهة (RTL) في الأماكن اللي بتكسر
- تنسيق التاريخ والأرقام بالمصري

عندنا شغل سابق في ريبو تاني (`erpnext-arabic-ui`) — طبقة ترجمة فوق واجهة ERPNext. بيتنقل هنا كملفات ترجمة جوه `erpnext_custom` بدل ما يبقى ريبو لوحده.

## 2. الوضع الليلي (Dark mode)

- ثيم غامق للواجهة، مع احترام إعداد المستخدم
- يشتغل مع العربية (RTL) من غير ما يكسر التخطيط

## 3. حقول الضريبة المصرية

- الرقم الضريبي (Tax ID) على العميل والمورد والشركة
- نسبة ضريبة القيمة المضافة كإعداد افتراضي على الشركة — النسبة القياسية في مصر 14%، **نتأكد منها وقت التنفيذ**
- قالب طباعة الفاتورة بالعربي فيه بيانات الضريبة
- مراجعة الفاتورة الإلكترونية المصرية: هل محتاجة تكامل خارجي ولا تكفي البيانات في الفاتورة

## طريقة التنفيذ

1. الكود بيتحط في `apps.json` بالشكل الرسمي:

```json
[
  { "url": "https://github.com/frappe/erpnext", "branch": "version-15" },
  { "url": "https://github.com/saifelsheikh300/erpnext", "branch": "main" }
]
```

2. الـimage بيتبني بالأمر الرسمي من دوكس frappe_docker (شوف آخر `SETUP.md`).

3. التعديل بيتسجل في الجدول تحت: التاريخ، إيه اللي اتغير، فين، وحالته.

## سجل التعديلات

| التاريخ | التعديل | الملفات | الحالة |
| --- | --- | --- | --- |
| — | هيكل الريبو والتركيب | `README.md` `SETUP.md` `docker-compose.yml` | خلص |
| — | الواجهة العربية | — | لسه |
| — | الوضع الليلي | — | لسه |
| — | حقول الضريبة المصرية | — | لسه |
| 2026-12-21 | EasyOrders bridge: طلبات المتجر تتحول Sales Order/Invoice، دفع COD، دفع مخزون، لوج | `customizations/apps/easyorders_bridge/` `customizations/install_easyorders_bridge.sh` `SETUP.md` | الكود جاهز — محتاج مفاتيح المتجر واختبار على متجر حقيقي |
| 2026-12-21 | تركيب كل التطبيقات في سكربت واحد: erpnext → hrms → easyorders_bridge → migrate (idempotent) | `install-bench-ubuntu.sh` `SETUP.md` | خلص |
| 2026-12-21 | زر «خطوات تفعيل جوجل درايف» في صفحتي Google Drive وGoogle Settings + قسم ٨ في SETUP.md | `customizations/apps/easyorders_bridge/easyorders_bridge/public/js/google_drive_steps.js` `hooks.py` `api.py` `SETUP.md` | خلص |
| 2026-12-21 | تركيب التلاتة على ماك: `install-bench-macos.sh` بنفس الـ ١٣ خطوة بأوامر brew + قسم ٧ بقى لينكس/ماك/ويندوز بجدول واحد في الأول | `install-bench-macos.sh` `SETUP.md` `README.md` | السكربت مكتوب، متجربش على ماك حقيقي |
| 2026-12-22 | accounting_extras: دورة حياة الشيك (وارد/صادر، تحصيل بـ Payment Entry، ارتجاع بقيد عكسي + رسوم) وتوزيع الأرباح على الشركاء بقيد واحد + ٣ تقارير + قسم ٩ في SETUP.md | `customizations/apps/accounting_extras/` `customizations/install_accounting_extras.sh` `install-bench-ubuntu.sh` `SETUP.md` `customizations/INSTALL.md` | الكود والاختبارات جاهزين — محتاج ضبط حسابات الشركة وقرارات ٩.٨ |

## Item codes
main(2)+sub(2)+serial(4) e.g. 01010001; field custom_item_group_code; scripts: Item Code Auto Hierarchical (server) + Item Code Auto From Group (client); needs server_script_enabled=1

## Item code mode switch
Stock Settings.custom_item_code_mode = Hierarchical (default) or Plain. Hierarchical = main(2)+sub(2)+serial(4); Plain = 4-digit serial only. Both scripts read it.

## Arabic stock translations
customizations/translations/stock_fixes_ar.csv = site-level Arabic translations for stock terms (source,translated). Apply as Translation records (language ar).

**قاعدة:** أي تطبيق جديد (hrms، easyorders_bridge، وأي حاجة بعدهم) بيتكتب في `install-bench-ubuntu.sh` وفي قسم **7** من `SETUP.md` في نفس الـ commit — عشان التركيب على أي جهاز يبقى أمر واحد، من غير خطوات خارجية.

**قاعدة تانية:** أي تفعيل خارجي (جوجل درايف، متجر EasyOrders، أي خدمة بعدهم) لازم يبقى عنده **زر «خطوات» جوه البرنامج نفسه**، والخطوات مكتوبة كمان في `SETUP.md`. مفيش تفعيل بيدخل من الدليل بس.

## التطبيقات اللي بتتركب مع النظام

| التطبيق | منين | بيعمل إيه |
| --- | --- | --- |
| `frappe` | مستودع Frappe الرسمي | الإطار نفسه |
| `erpnext` | مستودع Frappe الرسمي (`version-15`) | المحاسبة والمخزون والمبيعات والمشتريات |
| `hrms` | `github.com/frappe/hrms` (`version-15`) | الموظفين والحضور والإجازات والرواتب |
| `easyorders_bridge` | الريبو ده (`customizations/apps/`) | ربط متجر EasyOrders |
| `accounting_extras` | الريبو ده (`customizations/apps/`) | الشيكات وتوزيع الأرباح وحقوق الملكية |

ملاحظة عن HRMS: **Employee Contract مش موجود في hrms 15.64.13** — لو محتاج عقود موظفين دي حاجة مخصصة (شوف قسم 7.4 في `SETUP.md`).

## EasyOrders bridge
app: customizations/apps/easyorders_bridge (Frappe app, module "EasyOrders Bridge")
webhook: POST /api/method/easyorders_bridge.api.webhook — HMAC-SHA256 over "<X-EO-Timestamp>.<raw body>" with the client secret, 5-minute window, event_id dedupe, work in a background job
docs: the event carries resource_id only, so the order is read with GET /orders/{id}
order -> Sales Order or Sales Invoice (setting), customer matched by phone tail, item matched by product/variant SKU
COD paid order -> Payment Entry (Receive) against the document; skipped unless payment_method is in cod_payment_methods
stock: Bin actual_qty vs the product quantity read from the API, pushed as delta with an Idempotency-Key kept on the row
OAuth: authorization code + PKCE; the authorize host is a settings field because the docs only say DASHBOARD-HOST
not wired yet: tracking number (no field on the order; the note endpoint is ready), pushing ERPNext status back to the store

## accounting_extras
app: customizations/apps/accounting_extras (Frappe app, modules "Cheques", "Equity", "Accounting Extras")
cheque: submittable, status Received -> Under Collection -> Collected -> Returned (Cancelled on cancel); collecting posts one Payment Entry (Receive Debtors->Bank for an incoming cheque, Pay Bank->Creditors for an outgoing one) with the references table settling the invoices
return: a Journal Entry built from the Payment Entry's own GL rows, debit and credit swapped, so no account is guessed; fees are a second entry (expense against the same bank)
no duplicate: status machine checked first, then the row is locked (select ... for update), and an existing entry is returned instead of posting again
equity: Partner (percentage + accounts), Profit Distribution (ledger or manual net profit, split by percentage which must total 100, one Journal Entry: retained earnings debit / partner equity credits)
reports: Cheques Due Soon (post-dated cheques), Cheque Balances (by status and direction), Partner Equity (per-partner ledger balances)
accounts: all of them come from Accounting Extras Settings (one row per company) and the Partner record; nothing is hard-coded
open questions: see SETUP.md 9.8 (ledger entry at receipt, retained earnings account, equity vs payable on distribution, who bears the bounce fees, profit before or after tax)
