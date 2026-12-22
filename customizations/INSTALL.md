# تركيب التخصيصات على نسخة ERPNext جديدة

الملف ده مكتوب لحد ما ركّب ERPNext قبل كده ولا عمره شافه: كل أمر لوحده، ووظيفته، وشكل النجاح، وإيه تعمله لو فشل.

**إيه اللي بيحصل في الآخر:** موقع ERPNext شغال، واجهته بالعربي بخط IBM Plex Sans Arabic، وكود الصنف بيتولّد لوحده من كود مجموعة السلعة.

---

## الملفات المهمة في الريبو

| المسار | إيه ده |
|---|---|
| `customizations/install_customizations.sh` | السكربت اللي بيعمل كل حاجة على الموقع |
| `customizations/apps/plex_theme/` | تطبيق Frappe صغير، وظيفته الخط العربي |
| `customizations/item-codes/` | السكربتات اللي بتولّد كود الصنف (سيرفر + كلاينت) |
| `customizations/translations/` | الترجمة العربية وتسميات كروت المخزون |
| `customizations/apps/easyorders_bridge/` | تطبيق ربط متجر EasyOrders (اختياري — قسم 6 في SETUP.md) |
| `customizations/install_easyorders_bridge.sh` | سكربت تركيب تطبيق EasyOrders على الموقع |
| `customizations/apps/shipping_custody/` | تطبيق شركات الشحن وعهدة المناديب (اختياري — قسم 10 في SETUP.md) |
| `customizations/install_shipping_custody.sh` | سكربت تركيب تطبيق الشحن والعهد على الموقع |
| `customizations/apps/eta_compliance/` | تطبيق الفاتورة الإلكترونية المصرية (اختياري — قسم 9 في SETUP.md) |
| `customizations/install_eta_compliance.sh` | سكربت تركيب تطبيق الفاتورة الإلكترونية على الموقع |
| `customizations/apps/accounting_extras/` | تطبيق الشيكات وتوزيع الأرباح (اختياري — قسم 9 في SETUP.md) |
| `customizations/install_accounting_extras.sh` | سكربت تركيب تطبيق الشيكات على الموقع |
| `install-bench-ubuntu.sh` | تركيب ERPNext نفسه من الصفر على أوبونتو |
| `SETUP.md` | مسارات التركيب التانية (ويندوز/ماك/Docker) |

---

## قبل ما تبدأ

محتاج ٣ حاجات:

1. **bench شغال** على الجهاز (`bench --version` بيرد برقم إصدار، مش «command not found»).
2. **موقع ERPNext متثبت** عليه تطبيق `erpnext`.
3. **مستخدم Administrator** على الموقع.

اتأكد بالأوامر دي (كل أمر بيرد بحاجة، مش بس ما بيرجعش خطأ):

```bash
bench --version
ls ~/frappe/frappe-bench/sites
```

شكل النجاح: الأمر الأول بيطبع رقم زي `5.x.x`، والتاني بيعرض أسماء المواقع اللي عندك (مثلاً `site1.local` و`assets` و`apps.txt`).

لو الأول رد «command not found»، افتح تيرمنال جديد أو:

```bash
export PATH="$HOME/.local/bin:$PATH"
```

---

## خطوة 1 — نزّل الريبو

```bash
cd ~
git clone https://github.com/saifelsheikh300/erpnext.git
cd erpnext
```

إيه ده: بينزّل مجلد التخصيصات على جهازك. الريبو **خاص**، فلو طلب يوزر وباسورد، استخدم Personal Access Token من GitHub بدل الباسورد (Settings ← Developer settings ← Tokens).

شكل النجاح: `ls customizations` بيعرض `INSTALL.md  apps  install_customizations.sh  item-codes  translations`.

---

## خطوة 2 — (لو الموقع لسه مش متثبت) ركّب ERPNext الأول

لو عندك موقع شغال، اقفز لخطوة 3. لو الجهاز جديد خالص:

```bash
cd ~/erpnext
DB_ROOT_PASSWORD='باسورد-قوي-هنا' ADMIN_PASSWORD='باسورد-الأدمن-هنا' bash install-bench-ubuntu.sh
```

إيه ده: سكربت واحد بيعمل ١٠ حاجات بالترتيب: تحديث الحزم، تركيب MariaDB وRedis، ضبط باسورد root للداتابيز، تركيب Node 18 وyarn، تركيب Python 3.11 وbench، ثم `bench init` في `~/frappe/frappe-bench`، وبعده ينشئ موقع `site1.local` ويثبّت عليه `erpnext`.

وقت التنفيذ: من ٢٠ لـ٤٠ دقيقة على جهاز متوسط، لأنه بينزّل ERPNext كامل.

شكل النجاح في الآخر:

```
========== 10/10 تثبيت ERPNext على الموقع ==========
...
Installing erpnext...
Updating Dashboard for erpnext
```

وبعدها `ls ~/frappe/frappe-bench/sites` بيعرض `site1.local`.

**حاجات لازم تعرفها:** الباسوردين اللي بتمررهم بيتحفظوا في `site_config.json` جوه الموقع، فمتحطهمش في الريبو ولا في واتساب. لو نسيت باسورد الأدمن: `bench --site site1.local set-password Administrator`.

---

## خطوة 3 — شغّل سكربت التخصيصات

الأمر واحد:

```bash
bash ~/erpnext/customizations/install_customizations.sh site1.local ~/frappe/frappe-bench
```

- الأول: اسم الموقع (زي ما هو في `sites/`).
- التاني: مسار bench (اختياري، الافتراضي `~/frappe/frappe-bench`).

### إيه اللي بيحصل جوه، مرحلة مرحلة

**0/6 فحص قبل أي تعديل.** بيتأكد إن مجلد bench موجود، والموقع موجود، وأمر `bench` متاح، وتطبيق `erpnext` متثبت. لو أي حاجة ناقصة بيقف ويقول السبب قبل ما يلمس أي حاجة.

شكل النجاح: `ok: bench=/home/.../frappe-bench site=site1.local erpnext=installed`

**1/6 تشغيل الـ Server Scripts.** بيكتب `server_script_enabled = 1` في إعدادات الموقع. من غير السطر ده سكربت توليد كود الصنف ما بيشتغلش خالص، والأصناف بتتحفظ من غير كود.

**2/6 تطبيق الخط العربي.** بينسخ `apps/plex_theme` لـbench ويثبّته على الموقع. لو موجود مش بينزّله تاني.

**3/6 الحقول والسكربتات وأكواد المجموعات والترجمة.** بينشئ:
- حقل `custom_item_group_code` («كود المجموعة») في مجموعة السلعة.
- حقل `custom_item_code_mode` («طريقة كود السلعة»: Hierarchical أو Plain) في إعدادات المخزون.
- Server Script «Item Code Auto Hierarchical» — بيكوّد الصنف وقت الحفظ.
- Client Script «Item Code Auto From Group» — بيعرض الكود المتوقع وانت لسه بتختار المجموعة.
- Client Script «Item Group Code Hint» — بينبّهك لو المجموعة الجديدة من غير كود.
- **أكواد المجموعات الأساسية:** لو المجموعات موجودة بالاسم العربي (زي الموقع الشغال) بياخدها، ولو بالأسماء الإنجليزية (زي أي تثبيت جديد) بياخدها، ولو مش موجودة أصلاً بينشئها بالإنجليزي تحت `All Item Groups`، وبعدها يحط الكود: المنتجات 01، الخدمات 02، المواد الخام 03، المجمعات الفرعية 04، مستهلك 05.
- الترجمة العربية وتسميات كروت المخزون.

شكل النجاح: طبع JSON فيه أرقام، مثلاً:

```json
{'fields': 2, 'scripts': 3, 'groups': {'created': [], 'coded': ['Products = 01', ...], 'same_code_left_alone': []}, 'translations': {'rows': ..., 'labels': ...}}
```

- `fields` = عدد الحقول اللي اتعملت في التشغيل ده (صفر لو كانت موجودة).
- `created` = مجموعات اتعملت دلوقتي. `coded` = مجموعات أخدت كود دلوقتي. `same_code_left_alone` = مجموعات موجودة بالاسم التاني وسيبناها من غير كود (لو ظهرت، شوف «لو خطوة فشلت» تحت).
- `scripts` = 3 يعني السكربتات التلاتة اتظبطوا.

**4/6 بناء الأصول ومسح الكاش.** `bench build --app plex_theme` بيجهّز ملفات الواجهة، و`clear-cache` بيمسح الكاش القديم عشان التغييرات تظهر.

**5/6 فحص النتيجة.** بيطبع حالة كل حاجة: `true`/`false` لكل من السكربتات والحقول، وقايمة `groups_with_code`، وقايمة `groups_without_code`.

شكل النجاح: كل القيم `true`، و`groups_with_code` فيها الخمس مجموعات، و`groups_without_code` فاضية (أو فيها مجموعات فرعية انت مش محتاجها).

**6/6 رسالة الخلاصة.** بتقولك تفتح أنهي صفحات في المتصفح.

---

## خطوة 4 — شغّل الموقع

```bash
cd ~/frappe/frappe-bench
bench start
```

سيب التيرمنال ده مفتوح. في تيرمنال تاني (أو من المتصفح) افتح: `http://localhost:8000`

شكل النجاح: صفحة تسجيل دخول ERPNext، وبتدخل بـ`Administrator` والباسورد اللي حطته في خطوة 2.

---

## خطوة 5 — اتأكد إن كل حاجة وصلت

| افتح | المتوقع |
|---|---|
| `/app/stock` | الكروت بالعربي: إجمالي قيمة المخزون، إجمالي المستودعات، إجمالي السلع النشطة |
| `/app/item-group` | كل مجموعة أساسية في عمود «كود المجموعة» فيه رقم (01، 02، 03، 04، 05) |
| `/app/item/new` | بعد ما تختار مجموعة السلعة، كود الصنف بيتولّد لوحده قبل الحفظ |
| `/app/stock-entry/new` | العنوان «حركة مخزون جديد»، والحقل «نوع حركة المخزون» |

لو الكروت ظاهرة بالإنجليزي: `bench --site site1.local clear-cache` واعمل تحديث بـCtrl+Shift+R.

---

## خطوة 6 — (اختياري) مستخدم التسجيل

الموقع الشغال فيه مستخدم للفيديوهات اسمه `video@shrh.local` وعليه 19 دور. لو عايز نفس المستخدم على النسخة الجديدة:

```bash
cd ~/frappe/frappe-bench
bench --site site1.local execute plex_theme.permissions.run
bench --site site1.local set-password video@shrh.local
```

الأول بينشئ المستخدم بالأدوار الـ19. لو موجود، بيضيف الناقص بس، ومش بيشيل دور ومش بيلمس مستخدم تاني. التاني بتكتب بيه الباسورد بنفسك — السكربت مش بيحط باسورد ولا بيخزّنه.

للتأكد إن كل حاجة موجودة من غير أي تعديل:

```bash
bench --site site1.local execute plex_theme.permissions.run --kwargs '{"dry_run": 1}'
```

شكل النجاح: `{"user": "video@shrh.local", "created": false, "roles_added": []}`

---

## خطوة 7 — النسخ الاحتياطي المحلي كل 12 ساعة

المثبت بيثبّت مشغّل النسخ الاحتياطي المحلي ويجدوله كل 12 ساعة، وبعدها يشغّل أول نسخة فورًا للتأكد. مفيش أي سؤال تفاعلي، ومفيش rclone، ومفيش أي بيانات اعتماد في الكود.

- المشغّل: `~/.local/bin/erpnext-backup-local` (المصدر في الريبو: `customizations/local-backup.sh`).
- بينفذ `bench --site <site> backup --with-files`، ويتأكد إن المجموعة كاملة (قاعدة البيانات + الملفات العامة والخاصة + `site_config_backup.json`) قبل ما يمسح أي حاجة.
- بيحتفظ بآخر 7 مجموعات مكتملة ويمسح الأقدم منها. العدد بيتقرأ من **Backup Settings** لو التطبيق مركّب، وإلا 7.
- بيسجّل كل خطوة في `~/.local/state/erpnext-backup/<site>.log`.
- المجدول: `systemd timer` باسم `erpnext-backup.timer` (`OnCalendar=00/12`, `Persistent=true`) على أي جهاز فيه systemd؛ ولو مفيش systemd بيستخدم cron: `0 */12 * * *` + `@reboot`. الاتنين بيكمّلوا بعد إعادة التشغيل.
- إعادة تشغيل الإعداد بأمان: `bash customizations/setup-backup.sh site1.local ~/frappe/frappe-bench` (مش هيسأل أي سؤال).

أوامر يدوية:

```bash
bash ~/.local/bin/erpnext-backup-local site1.local ~/frappe/frappe-bench --force
ls -lh ~/frappe/frappe-bench/sites/site1.local/private/backups
```

اختبار الاسترجاع (مرة واحدة، على جهاز تجريبي مش على جهاز فيه بيانات حقيقية):

```bash
# 1) ارجع من النسخة على الموقع التجريبي
cd ~/frappe/frappe-bench
bench --site site1.local --force restore ~/frappe/frappe-bench/sites/site1.local/private/backups/<timestamp>-site1_local-database.sql.gz --with-public-files ~/frappe/frappe-bench/sites/site1.local/private/backups/<timestamp>-site1_local-files.tar --with-private-files ~/frappe/frappe-bench/sites/site1.local/private/backups/<timestamp>-site1_local-private-files.tar
# 2) تأكد إن الموقع فتح والبيانات موجودة
bench --site site1.local list-apps
```

### Dropbox (اختياري بالكامل)

النسخ المحلي شغال لوحده ومش محتاج Dropbox. لو حبيت ترفع نسخة على Dropbox كمان، المثبت بيسأل سؤال واحد في الآخر: «تحب نفعّل النسخ على Dropbox؟ (y/n)». لو اخترت n، أو مفيش تيرمنال تفاعلي، بيكمّل عادي من غير أي حاجة.

لو اخترت y، المثبت بيطبع خطوات إنشاء التطبيق، ويستنى منك App key وApp secret، ويحفظهم في `site_config.json` على الجهاز (مش في الريبو)، وبعدها بيطلعلك لينك الموافقة ويختبر رفع نسخة واحدة.

خطوات إنشاء التطبيق (مرة واحدة، بحسابك انت):

1. افتح https://www.dropbox.com/developers/apps واضغط **Create app**.
2. اختار **Scoped access**، ونوع الوصول Full Dropbox أو App folder.
3. من **Permissions** فعّل `files.content.write` و`files.content.read` و`files.metadata.read`، واضغط Submit.
4. من **Settings** هات **App key** و**App secret**.
5. في نفس الصفحة تحت **OAuth 2**، حط **Redirect URI**:
   `<site-url>/api/method/frappe.integrations.doctype.dropbox_settings.dropbox_settings.dropbox_auth_finish`

بعد كده في البرنامج: **Dropbox Settings** ثم **Allow Dropbox Access** ثم موافقة بحسابك. الـtokens بتتحفظ في الـDocType نفسه. الترددات المتاحة في البرنامج **Daily** و**Weekly** بس؛ النسخ كل 12 ساعة هو النسخ المحلي.

مهم: المتصفح لازم يوصل للموقع بالعنوان المسجل وقت الموافقة، لأن Dropbox بيرجع لـRedirect URI ده.

(لو حبيت Google Drive بدل Dropbox: موجود كمان في frappe — Google Settings (Client ID/Secret) ثم Google Drive ثم Authorize Google Drive Access، بنفس الفكرة: كل تثبيت بيربط حساب صاحبه.)

---

## خطوة 8 — حاجات مش في السكربت، ومقصودة

- **الشركات:** الموقع الشغال فيه 9 شركات (الشرقاوي وهي الافتراضية، شركة الشرح، و7 متاجر). دي بيانات تجاربك انت، مش إعداد نظام، فمش بنعيد إنشاءها على تثبيت جديد.
- **العملة والبلد:** `EGP` و`Egypt` بيتحددوا في معالج الإعداد (setup wizard) أول ما تعمل الشركة الأولى.
- **إعدادات الحسابات:** مفيش أي حاجة متظبطة فيها يدوي.
- **الأدوار والصلاحيات:** مفيش دور مخصص عندنا. فيه 23 صف Custom DocPerm على الموقع الشغال، كلهم بأدوار ERPNext الأصلية (System Manager, Stock Manager, Sales Manager, Accounts Manager, Purchase Manager, Purchase User)، ومفيش حاجة منهم مرتبطة بدور من عندنا.

---

## خطوة 9 — (اختياري) ربط EasyOrders

لو عندك متجر EasyOrders وعايز طلباته تتحول مستندات في ERPNext، فيه تطبيق تاني في الريبو اسمه `easyorders_bridge`:

```bash
bash ~/erpnext/customizations/install_easyorders_bridge.sh site1.local ~/frappe/frappe-bench
```

الشرح الكامل — المفاتيح، الـ webhook، وإزاي تجربه بـ curl وتوقيع — في [SETUP.md](../SETUP.md) قسم **6) ربط EasyOrders**.

شكل النجاح: بعد الأمر تلاقي شاشة `EasyOrders Settings` في ERPNext، واللوج في `EasyOrders Log`.

---

## خطوة 10 — (اختياري) الشيكات وتوزيع الأرباح

تطبيق تالت في الريبو اسمه `accounting_extras` بيدي الشيك دورة حياة كاملة (تحصيل وارتجاع وقيود)، وبيوزّع أرباح الفترة على الشركاء بقيد واحد:

```bash
bash ~/erpnext/customizations/install_accounting_extras.sh site1.local ~/frappe/frappe-bench
```

الشرح الكامل — الحسابات المطلوبة، الحالات، التقارير، والقرارات المحاسبية المفتوحة — في [SETUP.md](../SETUP.md) قسم **9**.

شكل النجاح: بعد الأمر تلاقي شاشة `Accounting Extras Settings` و`Cheque` و`Partner` في ERPNext، وسجل الشيكات في `Cheque Log`.

---

## لو خطوة فشلت

| الرسالة | السبب | الحل |
|---|---|---|
| `no bench at /home/.../frappe-bench` | المسار غلط | مرّر مسار bench الصح كوسيط تاني |
| `site site1.local not found` | اسم الموقع غلط | `ls ~/frappe/frappe-bench/sites` واكتب الاسم زي ما هو |
| `the bench command is not in PATH` | bench مش في المسار | `export PATH="$HOME/.local/bin:$PATH"` |
| `erpnext is not installed on ...` | الموقع اتعمل من غير erpnext | `bench --site site1.local install-app erpnext` |
| `ModuleNotFoundError: No module named 'plex_theme'` | التطبيق مش في bench | `bench get-app ~/erpnext/customizations/apps/plex_theme` ثم أعد السكربت |
| `App shipping_custody not found` | التطبيق مش متثبت على الموقع | `bench --site site1.local install-app shipping_custody` |
| `App plex_theme not found` | التطبيق مش متثبت على الموقع | `bench --site site1.local install-app plex_theme` |
| كود الصنف مش بيتولّد | Server Scripts مقفولة | `bench --site site1.local set-config server_script_enabled 1` ثم `bench --site site1.local clear-cache` |
| عمود «كود المجموعة» فاضي | المجموعات اتعملت باسم تاني | شوف `groups_without_code` من خطوة 5/6، وحدّد الكود يدوي من `/app/item-group` |
| `same_code_left_alone` فيه أسماء | المجموعة موجودة بالعربي والإنجليزي | سيب اللي بتستخدمه، والتاني امسحه أو اديله كود مختلف — مينفعش اتنين بنفس الكود |
| `Duplicate entry` وقت حفظ صنف | كود الصنف مكرر | اتأكد إن كل مجموعة ليها كود مختلف، والمسلسل جاي من نفس البادئة |
| الخط العربي مش ظاهر | الأصول مش مبنية أو الكاش قديم | `bench build --app plex_theme` ثم `bench --site site1.local clear-cache` |
| `bench build` فشل | node/yarn ناقص | `nvm use 18` ثم `npm install -g yarn` وأعد الأمر |
| `PermissionError` أو 403 وانت بتحفظ | المستخدم مش Administrator | ادخل بحساب Administrator |
| `--fix-broken install` مطلوب وقت تركيب الحزم | نسخة libexpat1 في صورة النظام مش متوافقة | `sudo apt-get -y --fix-broken install` وأعد خطوة 2 |

---

## إعادة التشغيل بأمان

السكربت **idempotent**: تشغيله تاني مش بيكرر حاجة ومش بيكسر حاجة.

- الحقول: مش بتتعمل تاني لو موجودة.
- السكربتات: بتتحدّث بنفس المحتوى (لو عدّلت فيهم في الريبو، التشغيل بيسحب التعديل).
- أكواد المجموعات: الكود بيتحط بس لو فاضي — **مش بيتغيّر** لو موجود، عشان ما يتغيّرش كود أصناف قديمة.
- الترجمة: بتتحدّث.

فلو أي حاجة باظت، شغّل نفس الأمر تاني:

```bash
bash ~/erpnext/customizations/install_customizations.sh site1.local ~/frappe/frappe-bench
```

---

## خطوة 11 — (اختياري) الفاتورة الإلكترونية المصرية (ETA)

لو الشركة مسجلة في منظومة الفاتورة الإلكترونية وعندها شهادة توقيع، فيه تطبيق في الريبو اسمه `eta_compliance` بيوقّع الفواتير ويبعتها لمصلحة الضرائب:

```bash
bash ~/erpnext/customizations/install_eta_compliance.sh site1.local ~/frappe/frappe-bench
```

مش هيبعت حاجة لوحده: لازم تفتح `/app/eta-settings` وتحط الـ Client ID والـ Client Secret والشهادة والـ Activity Code والـ Branch ID وتعلّم «مفعّل».

الشرح الكامل — التسجيل عند ETA، الإعداد حقل بحقل، الاختبار على Sandbox، والأخطاء الشائعة — في [SETUP.md](../SETUP.md) قسم **9) الفاتورة الإلكترونية المصرية (ETA)**.

شكل النجاح: بعد الأمر تلاقي شاشة `ETA Settings` في ERPNext، وزرار «إرسال للفاتورة الإلكترونية» على الفاتورة، واللوج في `ETA Submission Log`.

---

## خطوة 12 — (اختياري) شركات الشحن وعهدة المناديب

لو بتتعامل مع شركات شحن وعايز تسوّيها شهريًا، أو عندك مناديب بيشيلوا بضاعة معاهم، فيه تطبيق في الريبو اسمه `shipping_custody`:

```bash
bash ~/erpnext/customizations/install_shipping_custody.sh site1.local ~/frappe/frappe-bench
```

الشرح الكامل — الإعداد، دورة الشحنة، التسوية الشهرية، ودورة العهدة — في [SETUP.md](../SETUP.md) قسم **10) شركات الشحن وعهدة المناديب**.

شكل النجاح: بعد الأمر تلاقي شاشات `Shipping Settings` و`Shipping Company` و`Shipment` و`Shipping Settlement` و`Rep Custody` في ERPNext، وتلات تقارير تحت اسم كل واحد.

---

## حالة التحقق

- تم تشغيل السكربت كاملًا (`install_customizations.sh`) على تثبيت جديد تمامًا في بيئة اختبار منفصلة (bench جديد + سايت جديد)، وانتهى بنجاح حتى الخطوة 6/6.
- نتيجة `plex_theme.setup.check` بعد التشغيل: كل الفحوص true، و`groups_without_code` فارغة، والرموز: Products 01، Services 02، Raw Material 03، Sub Assemblies 04، Consumables 05.
- إعادة تشغيل السكربت مرة ثانية لم تنشئ مجموعات جديدة ولم تغيّر أي رمز (`created: []`، `coded: []`)، أي أن السكربت idempotent.
- ما لم يُختبر بعد: التثبيت الكامل من صفر على سيرفر Ubuntu جديد فيه systemd عبر `install-bench-ubuntu.sh`، وربط Google Drive من داخل البرنامج (المسار موثّق، بس مش متجرب بحساب حقيقي).

---

## الأداء على الأجهزة الضعيفة (أقل من 6 جيجا رام)

السكريبت بيقرا الرام من `/proc/meminfo` بنفسه، ولو إجمالي الذاكرة أقل من 6 جيجا بيفعّل **بروفايل «رام قليلة»** أوتوماتيك. مش محتاج تعمل حاجة، ومفيش أي سؤال.

**اللي بيتغيّر في البروفايل:**

| المكان | الإعداد | على جهاز 2 جيجا | على جهاز 4 جيجا |
|---|---|---|---|
| MariaDB | `innodb_buffer_pool_size` (25% من الرام) | 512M | 1024M |
| MariaDB | `innodb_log_file_size` | 48M | 48M |
| MariaDB | `max_connections` | 50 (بدل 151) | 50 |
| MariaDB | `performance_schema` | off | off |
| Redis (كاش) | `maxmemory` + `allkeys-lru` | 128mb | 128mb |
| Redis (طابور) | `maxmemory` + `noeviction`، من غير persistence | 128mb | 128mb |
| bench | عدد عمّال الطوابير | عامل واحد | عامل واحد |
| bench | `scheduler_tick_interval` | 300 ثانية (بدل 60) | 300 ثانية |
| bench | `watch` (إعادة بناء الأصول) | مقفول | مقفول |

**فين بتتحفظ:** `99-erpnext-performance.cnf` في إعدادات MariaDB، و`config/redis_cache.conf` و`config/redis_queue.conf` و`Procfile` و`sites/common_site_config.json` جوه مجلد bench. كلها ملفات إعداد حقيقية، وآمن إن السكربت يتشغّل أكتر من مرة.

**على الأجهزة القوية (6 جيجا أو أكتر):** البروفايل مش بيتطبق خالص، ولو كان متطبق قبل كده بيتشال تلقائي (العمّال و`scheduler` بيرجعوا لطبيعتهم)، ما عدا إعداد MariaDB المتحفظ (`innodb_buffer_pool_size` = 25% من الرام بحد أقصى 4096M).

**إزاي تشغّله بإيدك في أي وقت:**

```bash
bash ~/erpnext/customizations/tune-performance.sh --bench ~/frappe/frappe-bench
```

وقبل أي تغيير تقدر تشوف هو هيعمل إيه بس: زوّد `--dry-run`.

---

## تحديث التطبيقات من غير إعادة تثبيت

لو عندك تثبيت قديم وعايز تنزّل التحديثات الجديدة (زي الـWorkspaces العربية أو تعديلات التطبيقات)، مش محتاج تعيد التثبيت. شغّل:

```bash
bash ~/erpnext/customizations/update-apps.sh site1.local ~/frappe/frappe-bench
```

أو لو معاك ملف المثبت بس (من غير مجلد customizations):

```bash
bash update-apps.sh --installer ~/install-bench-ubuntu.sh
```

السكربت بيحدّث ملفات التطبيقات من نفس الـpayload المدمج في المثبت، ويسجّل أي تطبيق جديد، وبعدها يعمل `bench --site <site> migrate` — وده اللي بيستورد الـWorkspaces الجديدة. آمن يتشغّل أكتر من مرة، ومش بيمسح أي بيانات.

بعد migrate، لو الـWorkspaces مش ظاهرة في الشريط الجانبي: اعمل خروج ودخول، أو `bench --site site1.local clear-cache`.

### القائمة الجانبية بعد التثبيت

| البند | جاي من | جواه |
|---|---|---|
| المحاسبة | ERPNext + accounting_extras | المحاسبة العادية، وكمان بطاقتين: «الشيكات» و«توزيع الأرباح» |
| الشحن والعهد | shipping_custody | الشحنات، تسويات الشحن، عهدة المناديب، والتقارير |
| التكاملات | easyorders_bridge + eta_compliance | إيزي أوردرز (الإعدادات، الأوردرات، ربط الأصناف، سجل المزامنة) والفاتورة الإلكترونية (الإعدادات، سجل الإرسال) |
| الموارد البشرية | hrms | الموظفين والحضور والإجازات — بيظهر لما hrms يكون متثبت |
| الرواتب | hrms | مسير الرواتب والسلالم والبدلات |

الشيكات وتوزيع الأرباح **مش بنود لوحدهم** في الشريط: مكانهم جوه «المحاسبة». وأي بند جاي من hrms بيتسمّى بالعربي كمان (الإجازات، التوظيف، الأداء، الورديات والحضور، صرف الرواتب، الضرائب والمزايا، دورة حياة الموظف، مطالبات المصروفات).

لو بند رجع إنجليزي بعد تحديث hrms، أو بطاقات المحاسبة اختفت، شغّل:

```bash
bench --site site1.local execute plex_theme.setup.apply_workspaces
```

بيرجّع الأسماء العربية ويضيف بطاقات المحاسبة من غير ما يمسح أي حاجة، وآمن يتشغّل أكتر من مرة.

### دليل التكامل جوه البرنامج

من القائمة الجانبية: **التكاملات → إيزي أوردرز → دليل التكامل للمبرمج**، أو على طول `/app/integration-guide`.
الصفحة دي بتعرض نفس محتوى `integration-api.md` (اللي في جذر الريبو) بس جوه الديسك، بالعربي والإنجليزي مع RTL وجداول وبلوكات كود.

- المحتوى **بيتولّد من الملف نفسه**، مش نسخة يدوية: وقت التثبيت وكل `bench migrate` بنقرا أحدث نسخة موجودة على الجهاز (`~/erpnext/integration-api.md` أو `~/src/erpnext-main/customizations/integration-api.md` أو النسخة اللي جوّه التخصيصات) وبنخزّنها للموقع.
- بعد أي تعديل في الملف: `bench --site site1.local migrate` أو `bench --site site1.local execute plex_theme.guide.refresh`.
- الصفحة مفتوحة لـSystem Manager. لو عايز تفتحها لحد تاني: DocType → Integration Guide → Permissions.

---

## HR (Frappe HR) — بيتثبت افتراضيًا

تطبيق `hrms` (Frappe HR) **بيتثبت افتراضيًا** مع المثبت. لو الجهاز ضعيف (زي 4 جيجا) وعايز تقفله:

```bash
INSTALL_HR=0 bash ~/install-bench-ubuntu.sh
```

**اللي بيضيفه:** موديولين (HR وPayroll) — الموظفين، الحضور (Attendance وEmployee Checkin)، الإجازات (Leave Application/Allocation)، التقييم (Appraisal وKRA/Goals)، التعيين والانتقال والانفصال، السلف، الشكاوى، التدريب، ورديات العمل؛ وفي الرواتب: Salary Structure/Assignment، Salary Slip، Payroll Entry، Salary Component، Income Tax Slab، إقرارات الإعفاء الضريبي، Gratuity، الحوافز والبدلات.

**اللي مش هيعمله:** مفيش قواعد مصرية جاهزة. شرائح ضريبة كسب العمل المصرية بتتحط يدويًا في **Income Tax Slab**، والتأمينات الاجتماعية بتتظبط كـ**Salary Component** بالنسبة المطلوبة، ومفيش ربط بمنظومة ETA للرواتب ولا نماذج 1/2/6. الحضور كمان محتاج جهاز بصمة أو إدخال يدوي (مفيش تكامل بصمة جاهز).
