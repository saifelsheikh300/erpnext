**الريبو:** <https://github.com/saifelsheikh300/erpnext>

# النسخ الاحتياطي والاسترجاع

الصفحة دي فيها كل حاجة عن النسخ الاحتياطي: إزاي تظبطه، فين بتروح الملفات، وإزاي ترجّع نسخة لو حصلت مشكلة.

## ١) النسخ الاحتياطي مش من سكريبت التثبيت

**قاعدة ثابتة:** أي حاجة لها علاقة بالنسخ الاحتياطي وبتتظبط من جوه البرنامج نفسه — **مش بتتضاف في سكريبت التثبيت.**

يعني السكريبت بيخلّص تثبيت وبس. مفيش cron ولا timer بيظبطه، ومفيش جدولة بتتكتب من بره. الجدولة والميعاد وعدد النسخ كلها من **Settings ← Backup Settings** جوه ERPNext.

اللي السكريبت بيعمله حاجة واحدة بس: بيحط مشغّل النسخ `~/.local/bin/erpnext-backup-local` (المصدر: `customizations/local-backup.sh`)، لأن Backup Settings بينده عليه لما يحين الميعاد.

## ٢) الظبط من جوه البرنامج (Tools ← Backup)

1. من الشريط العلوي: **Tools** ← **Backup** (أو اكتب في البحث: Backup Settings).
2. علّم على **Backup with files** — من غيرها النسخة بتطلع قاعدة بيانات بس، من غير صور ولا مرفقات.
3. اختار **Backup Frequency** (كل يوم، أو كل كام ساعة، حسب اللي يريحك).
4. احفظ.
5. عايز نسخة على طول؟ اضغط **Take Backup**.

## ٣) نسخة من التيرمنال

لو عايز تعملها بإيدك، من غير ما تفتح الواجهة:

```bash
cd ~/frappe/frappe-bench
bench --site site1.local backup --with-files
```

## ٤) مكان الملفات على السيرفر

```
~/frappe/frappe-bench/sites/site1.local/private/backups
```

كل نسخة بتطلع ٤ ملفات:

| الملف | إيه فيه |
| --- | --- |
| `*-database.sql.gz` | قاعدة البيانات |
| `*-site_config_backup.json` | إعدادات الموقع |
| `*-files.tar` | المرفقات العامة |
| `*-private-files.tar` | المرفقات الخاصة |

## ٥) الرفع التلقائي على دروب بوكس

خطوتين، بالترتيب:

**الخطوة الأولى — المفتاح والتوكن:** **Settings ← Dropbox Settings**، حط الـApp Key والـApp Secret، واضغط **Allow Dropbox Access** ووافق بحسابك.

**الخطوة التانية — تفعيل الرفع:** **Settings ← Backup Settings**، وعلّم على الرفع على دروب بوكس (Upload to Dropbox) واحفظ.

بعد كده الملفات بتوصل في دروب بوكس تحت:

```
Dropbox ← Apps ← erpnext-backup ← database
```

## ٦) مهم جدًا: اللي بيوصل دروب بوكس ملفين بس

**دروب بوكس بيستقبل ملفين لكل نسخة:**

- `database.sql.gz`
- `site_config_backup.json`

**ملفات الصور والمرفقات مش بترفع:** `files.tar` و`private-files.tar` مش بيروحوا دروب بوكس خالص.

يعني لو حصلت مشكلة والسيرفر ضاع، هترجع قاعدة البيانات، لكن **الصور والمرفقات مش هترجع معاها**. لازم تاخدهم بإيدك: انسخهم على فلاشة، أو ارفعهم على درايف بنفسك، أو نزّلهم من السيرفر بانتظام.

## ٧) تحذير الأسماء: `site1.local` ولا `site1_local`؟

الاسمين واحد بس مكتوبين بطريقتين:

- **في الأوامر:** `site1.local` (بنقطة) — `bench --site site1.local backup`
- **في اسم الملف:** `site1_local` (بشرطة سفلية) — `20261223_104500-site1_local-database.sql.gz`

النقطة بتتحول شرطة سفلية جوه اسم الملف. لو بتدور على ملف نسخة في المجلد، دوّر على `site1_local` مش `site1.local`.

## ٨) الاسترجاع (رجّع نسخة)

**قبل ما تبدأ:** الاسترجاع **بيمسح قاعدة البيانات الحالية كلها** ويحط مكانها اللي في النسخة. أي شغل اتعمل بعد تاريخ النسخة بيروح. فخد نسخة جديدة من الوضع الحالي الأول لو ينفع.

```bash
cd ~/frappe/frappe-bench

# ١. وقّف الموقع للناس
bench --site site1.local set-maintenance-mode on

# ٢. رجّع قاعدة البيانات (لو معاك ملفات، زوّد الفلاجز)
bench --site site1.local --force restore ~/frappe/frappe-bench/sites/site1.local/private/backups/20261223_104500-site1_local-database.sql.gz

# ولو معاك ملفات الصور كمان:
# bench --site site1.local --force restore <ملف الداتابيز>.gz \
#   --with-public-files  <ملف files.tar> \
#   --with-private-files <ملف private-files.tar>

# ٣. طبّق التغييرات
bench --site site1.local migrate

# ٤. أعِد تشغيل السيرفر
bench restart

# ٥. افتح الموقع للناس تاني
bench --site site1.local set-maintenance-mode off
```

**لو `bench restart` مش موجود على جهازك**، استخدم خدمة النظام:

```bash
sudo systemctl restart erpnext
```

## ٩) التحقق بعد الرجوع

متطمنش إن الرجوع نجح غير لما تشوف الأرقام دي بعينك:

1. **عدد الأصناف:** Inventory ← Item List، شوف العدد.
2. **عدد الفواتير:** Accounting ← Sales Invoice، شوف العدد.
3. **آخر فاتورة:** افتح أحدث فاتورة وشوف تاريخها واسم العميل — لازم تكون من تاريخ النسخة أو قبله.
4. **صور الأصناف:** افتح صنف ليه صورة، شوفها ظاهرة ولا مربع فاضي.

بعد ما تتأكد إن كل حاجة سليمة: **اعمل نسخة جديدة على طول** (Take Backup) — عشان يبقى عندك نقطة رجوع للوضع اللي اتأكدت منه.

## ١٠) أعطال سريعة

| المشكلة | السبب | الحل |
| --- | --- | --- |
| `Site site1_local not found` | كتبت اسم الملف بدل اسم الموقع | في الأوامر استخدم `site1.local` بالنقطة |
| `Site site1.local not found` | الموقع مش موجود بالاسم ده | `ls ~/frappe/frappe-bench/sites` وشوف الأسماء الصح |
| الملف `.gz` مش عارف أستخدمه | فاكر إنه محتاج فك ضغط | مش محتاج — `bench restore` بيفك الضغط لوحده |
| دروب بوكس مش بيرفع حاجة | Dropbox Settings ناقص أو التفعيل مقفول | راجع Dropbox Settings (Key وSecret وAllow Access) وبعدها علّم الرفع في Backup Settings |
| الصور ناقصة بعد الرجوع | `files.tar` و`private-files.tar` مش مسترجعين | رجّع تاني بـ`--with-public-files` و`--with-private-files`، أو فك الملفات بإيدك في `sites/site1.local/public/files` |
| النسخة طلعت من غير ملفات | `Backup with files` مش معلّم | علّم عليها في Backup Settings واعمل Take Backup تاني |
| `bench restart` بيقول command not found | مفيش supervisor على الجهاز | `sudo systemctl restart erpnext` |

---

**مصادر ذات صلة:** [manual.md](../manual.md) للخطوات اليدوية، و[README.md](../README.md) للبداية.
