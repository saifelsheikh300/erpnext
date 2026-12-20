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

## Item codes
main(2)+sub(2)+serial(4) e.g. 01010001; field custom_item_group_code; scripts: Item Code Auto Hierarchical (server) + Item Code Auto From Group (client); needs server_script_enabled=1

## Item code mode switch
Stock Settings.custom_item_code_mode = Hierarchical (default) or Plain. Hierarchical = main(2)+sub(2)+serial(4); Plain = 4-digit serial only. Both scripts read it.

## Arabic stock translations
customizations/translations/stock_fixes_ar.csv = site-level Arabic translations for stock terms (source,translated). Apply as Translation records (language ar).
