# تركيب التخصيصات على نسخة جديدة

الهدف: بعد `bench new-site` تشغّل أمر واحد، فتطلع النسخة مترجمة عربي، بالخط العربي، وبالتكويد التلقائي لأكواد الأصناف.

## قبل ما تبدأ
- bench شغال وفيه تطبيق `erpnext` مثبت على الموقع.
- داخل بأي مستخدم عنده صلاحية Administrator.

## الخطوات بالترتيب

1. نزّل الريبو:
   ```
   git clone https://github.com/saifelsheikh300/erpnext.git
   cd erpnext
   ```

2. شغّل سكربت التخصيصات (اسم الموقع ثم مسار bench):
   ```
   bash customizations/install_customizations.sh site1.local ~/frappe-bench
   ```

   إيه اللي السكربت بيعمله بالترتيب:
   - `server_script_enabled = 1` في إعدادات الموقع — من غيرها الـ Server Script ما بيشتغلش خالص.
   - يثبّت تطبيق `plex_theme` (خط IBM Plex Sans Arabic للواجهة).
   - ينشئ الحقول المخصصة: `custom_item_group_code` في مجموعة السلعة، و`custom_item_code_mode` في إعدادات المخزون.
   - ينشئ/يحدّث الـ Server Script «Item Code Auto Hierarchical» والـ Client Script «Item Code Auto From Group».
   - يظبط أكواد مجموعات السلع (المنتجات=01، الخدمات=02، المواد الخام=03، المجمعات الفرعية=04، مستهلك=05) — بس لو المجموعات موجودة بنفس الأسماء دي.
   - يحمّل الترجمة العربية (178 سطر) ويظبط تسميات كروت المخزون.
   - يعمل `bench build` و`clear-cache`.

3. شغّل الموقع:
   ```
   cd ~/frappe-bench && bench start
   ```

## إزاي تعرف إنه نجح
- `/app/stock` → الكروت: إجمالي قيمة المخزون، إجمالي المستودعات، إجمالي السلع النشطة.
- `/app/stock-entry/new` → العنوان «حركة مخزون جديد» والاسم «نوع حركة المخزون».
- `/app/item/new` → بعد اختيار مجموعة السلعة، كود السلعة بيتولّد لوحده.

## إعادة التشغيل
السكربت idempotent: تشغيله تاني مش بيكرر ولا بيكسر حاجة.

## لسه ناقص
- إعداد النسخ الاحتياطي اليومي على Google Drive (هيتضاف هنا بنفس الترتيب لما يخلص).
- لو مجموعات السلع عندك بأسماء تانية، عدّل القاموس `GROUPS` في `apps/plex_theme/plex_theme/setup.py`.
