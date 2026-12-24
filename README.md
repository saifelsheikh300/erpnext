**الريبو:** <https://github.com/saifelsheikh300/erpnext>

# ERPNext v15: من أين تبدأ

الصفحة دي بتقولك تفتح أنهي ملف، ومفيش خطوات تثبيت جواها.

## إنت على أنهي جهاز؟

- **ويندوز ٧؟** ← [windows7.md](windows7.md). فيه كل حاجة: VirtualBox، وأوبونتو جواه، وبعدها المثبّت.
- **ويندوز ١٠ أو ١١؟** ← [windows.md](windows.md). فيه WSL وأوبونتو، وبعدها المثبّت.
- **لينكس (أوبونتو) على الجهاز نفسه؟** ← [linux.md](linux.md). نزّل المثبّت وشغّله، خلاص.

**الأوامر جوه أوبونتو واحدة في التلاتة.** اللي بيختلف هو إزاي توصل للطرفية، وإزاي الجهاز بيقوم لوحده بعد ريستارت.

## الحالة اللي إنت فيها × البيئة

| إنت عايز إيه | ويندوز ٧ + VirtualBox | ويندوز ١٠/١١ + WSL | لينكس |
| --- | --- | --- | --- |
| **تثبيت جديد من صفر** | [windows7.md](windows7.md) من خطوة ١ | [windows.md](windows.md) من خطوة ١ | [linux.md](linux.md) من خطوة ١ |
| **التثبيت وقف في النص** | أعد الأمر من خطوة ١٠ في [windows7.md](windows7.md)، وشوف [أعطال وحلول](windows7.md#أعطال-وحلول) | [لو السكربت فشل](windows.md#لو-السكربت-فشل) | [لو السكريبت فشل](linux.md#لو-السكريبت-فشل) |
| **الموقع مش بيفتح / الخدمة واقفة** | [TROUBLESHOOTING.md](TROUBLESHOOTING.md) أعطال ٢ و٣ و٤ و٦ | نفس الأعطال | نفس الأعطال |
| **الشريط العلوي مش ظاهر** | [TROUBLESHOOTING.md](TROUBLESHOOTING.md) عطل ١ | نفس العطل | نفس العطل |
| **الجهاز مش بيقوم لوحده** | [windows7.md](windows7.md) خطوة ١٣ + عطل ١٩ | [windows.md](windows.md) خطوة ١.٣ | مش محتاج: الخدمة بتقوم مع البوت |
| **نسخة احتياطية** | [docs/BACKUP-RESTORE.md](docs/BACKUP-RESTORE.md) | نفس الملف | نفس الملف |
| **استرجاع نسخة على جهاز جديد** | [restore.md](restore.md) | [restore.md](restore.md) | [restore.md](restore.md) |
| **تحديث أو إصلاح بعد تغيير في الريبو** | أعد المثبّت، وبعدها `fix-services.sh` لو الخدمة اتلخبطت | نفس الحاجة | نفس الحاجة |

**الأوامر السريعة اللي بتتكرر في التلات بيئات:**

```bash
# يصلّح خدمات systemd و redis من غير إعادة تثبيت
curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext-15/main/fix-services.sh | bash

# يرجّع نسخة احتياطية من ~/backups
curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext-15/main/restore-backup.sh | bash
```

## اللي هينزل في الآخر

ERPNext v15 شغال على `http://localhost:8000`، وتطبيق `easyorders_bridge` مركّب عليه، والموقع بيقوم لوحده كل ما تفتح الجهاز. النسخ الاحتياطي بيتظبط من جوه البرنامج (Backup Settings).

**الطريق المعتاد:** أوبونتو الأول، وبعدها المثبّت بأمر واحد. ولو المثبّت فشل، الخطوات اليدوية كلها في [manual.md](manual.md)، وبتشتغل على ويندوز ولينكس.

## محطات السكريبت (١٦)

| # | المحطة | يقابل في [manual.md](manual.md) |
| --- | --- | --- |
| 0 | فحص الجهاز | مفيش |
| 1 | حزم النظام | المحطة ٣ |
| 2 | الخدمات: MariaDB و Redis و cron | المحطة ٣ |
| 3 | الباسوردات | المحطة ٤ |
| 4 | ضبط root بتاع MariaDB | المحطة ٤ |
| 5 | node 18 و yarn | المحطة ٥ |
| 6 | uv و bench | المحطة ٦ |
| 7 | تنزيل frappe و erpnext | المحطة ٧ |
| 8 | bench init | المحطة ٨ |
| 9 | إنشاء الموقع | المحطة ٩ |
| 10 | تركيب erpnext | المحطة ١٠ |
| 11 | easyorders_bridge وأنيميشن القائمة | المحطة ١١ |
| 12 | migrate و build | المحطة ١٢ |
| 13 | خدمة systemd | المحطة ١٣ |
| 14 | الوصول من بره (Tailscale Funnel) | المحطة ١٤ |
| 15 | الفحص الذاتي النهائي | مفيش |
| 16 | الملخص | مفيش |

المحطتين ١٥ و١٦ زيادة على اليدوي: الأولى بتفحص اللي اتعمل وتقولك أي بند محتاج إيدك، والتانية ملخص بالباسوردات والروابط. السكريبت آمن يتشغّل أكتر من مرة، وبيكمّل من اللي وقف عنده.

## الخدمات اللي بتقوم مع الجهاز

المثبّت بيكتب أربع وحدات systemd، بهذا الترتيب:

| الوحدة | بتعمل إيه |
| --- | --- |
| `erpnext-redis` | redis على `11000` (الطابور) و`13000` (الكاش) من `config/redis_queue.conf` و`config/redis_cache.conf` |
| `erpnext` | `bench serve --port 8000` |
| `erpnext-worker` | `bench worker --queue short,default,long` |
| `erpnext-scheduler` | `bench schedule` |

الترتيب مضمون بـ`Wants=` و`After=`: redis الأول، ثم الموقع، ثم الـworker والـscheduler. لو أي حاجة منهم اتلخبطت: `fix-services.sh`.

## النسخ الاحتياطي

**النسخ الاحتياطي مش خطوة تثبيت.** بيتظبط من جوه البرنامج نفسه:

- **Tools ← Backup** (نفس صفحة Backup Settings): علّم على **Backup with files**، واختار **Backup Frequency**، و**Take Backup** لنسخة فورية.
- **Settings ← Dropbox Settings** ثم **Allow Dropbox Access**: لو عايز نسخة على Dropbox كمان.

**التفاصيل الكاملة** (مكان الملفات، واللي بيوصل Dropbox واللي مش بيوصل): [docs/BACKUP-RESTORE.md](docs/BACKUP-RESTORE.md).

**ترجّع النسخة على جهاز جديد؟** الأمر الواحد والخطوات كلها في [restore.md](restore.md).

## الملفات في الريبو

| الملف | إيه فيه |
| --- | --- |
| `README.md` | الملف ده: الراوتر وجدول الحالات |
| `windows.md` | ويندوز ١٠/١١: WSL وأوبونتو، والتثبيت بالمثبّت |
| `windows7.md` | ويندوز ٧: VirtualBox وأوبونتو سيرفر، المثبّت، والأعطال بالتفصيل |
| `linux.md` | لينكس: أوبونتو مباشرة، والتثبيت بالمثبّت |
| `manual.md` | الخطوات اليدوية كلها، على أي جهاز |
| `uninstall.md` | المسح لكل حالة، مع التأكد إنه اتمسح |
| `restore.md` | رجّع نسخة احتياطية على جهاز جديد |
| `TROUBLESHOOTING.md` | كل الأعطال اللي ظهرت فعلًا في مكان واحد، مرقّمة، ومع كل عطل البيئات اللي بيحصل فيها |
| `install-erpnext-wsl.sh` | المثبّت بتاع ويندوز (WSL2)، ١٦ محطة |
| `install-bench-ubuntu.sh` | المثبّت بتاع لينكس (أوبونتو 22.04 و24.04)، نفس الـ١٦ محطة |
| `fix-services.sh` | يصلّح خدمات systemd و redis بأمر واحد، من غير إعادة تثبيت |
| `restore-backup.sh` | يرجّع نسخة احتياطية بأمر واحد |
| `doctor.sh` (جوه `customizations/`) | فحص وإصلاح ذاتي |
| `customizations/` | كل تخصيصاتنا: `plex_theme` و`easyorders_bridge` وغيرها |
| `integration-api.md` | دليل التكامل للمبرمج (بيظهر جوه النظام كمان) |
| `docs/BACKUP-RESTORE.md` | النسخ الاحتياطي والاسترجاع بالتفصيل |
| `api-smoke-test.sh` | اختبار سريع لواجهة ERPNext API على سايت شغال |
| `install/` | ملفات الخدمة والتشغيل البديل |
| `.devcontainer/` | تشغيل ERPNext على Codespaces |
| `SETUP.md` و`CHANGES.md` و`docker-compose.yml` | مراجع ونسخة Docker، مش جزء من المسار |

## حالة التجربة

اللي **اتجرب فعلًا** على جهاز ويندوز حقيقي (WSL2، أوبونتو 24.04): حزم أوبونتو، MariaDB و Redis و cron، node و yarn، uv و bench، تنزيل frappe و erpnext، `bench init`، `new-site`، `install-app erpnext`، `install-app easyorders_bridge`، `migrate` و`build`، وخدمة systemd قامت لوحدها.

اللي **مش متجرب**: أوامر ويندوز نفسها (`wsl --install`، `wsl --unregister`)، والماك (مش مدعوم). السكربتات اتجربت على بيئة فيها أوامر وهمية بدل apt و bench و MariaDB و systemd: الترتيب، والاستئناف، وملفات الخدمة، والملخص.

## لو حصلت مشكلة

ابدأ من [TROUBLESHOOTING.md](TROUBLESHOOTING.md): كل عطل مرقّم، وفيه الأعراض والسبب والحل وأمر التحقق، ومكتوب جنبه في أنهي بيئات بيحصل.

أشهر تلاتة:

```bash
# الخدمة واقفة أو بترجع تقع
curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext-15/main/fix-services.sh | bash

# شوف اللوج
sudo journalctl -u erpnext -n 30 --no-pager

# الموقع بيرد؟
curl -I http://localhost:8000
```

ولو المشكلة في النسخ الاحتياطي أو الرجوع لنسخة: [restore.md](restore.md).

- التشغيل التلقائي بعد الريستارت: [windows.md](windows.md#التشغيل-التلقائي-بعد-ريستارت-الجهاز)

<!-- reset-erpnext -->
## إعادة ضبط كاملة (مسح كل حاجة)

لو عايز تبدأ من الأول وتمسح كل اللي المثبت عمله — خدمات systemd، قواعد البيانات المعلقة، مجلد bench، المصادر، وإعداد التشغيل التلقائي:

```bash
curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext-15/main/reset-erpnext.sh -o /tmp/reset.sh && bash /tmp/reset.sh
```

- بيطبع كل اللي هيتحذف الأول، وبيسألك تأكيد (`yes`) قبل ما يمسح.
- للتنفيذ بدون سؤال: `bash /tmp/reset.sh --yes`.
- آمن: مسارات محددة بس (مفيش globs واسعة)، ولو مفيش حاجة يمسحها بيقول «مفيش حاجة» ويكمل.
- بياخد نسخة `.bak` من `~/.profile` و `/etc/wsl.conf` قبل أي تعديل.

### تشغيل تلقائي على ويندوز (WSL / VirtualBox)

المثبت على WSL بيعمل ملف `start-erpnext-on-logon.vbs` في مجلد Startup بتاع ويندوز، وده اللي بيخلي WSL (وبالتالي خدمة ERPNext) تقوم لوحدها أول ما الجهاز يفتح. باشيله ومعاه أي Scheduled Task أو Run key أو اختصار VirtualBox:

```powershell
powershell -ExecutionPolicy Bypass -File reset-windows.ps1
```

بيطبع كل اللي هيتحذف الأول ويسألك تأكيد (`-Yes` للتخطي)، وبيشتغل على أسماء مطابقة بس (erpnext / ubuntu / virtualbox / vbox) — مفيش مسح عشوائي.

---

## إزاي تحدّث (Update)

التحديث بقى أمر واحد، وبيعمل نسخة احتياطية الأول وبيرجّعها لوحده لو أي خطوة فشلت:

```bash
curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext-15/main/update-erpnext.sh -o /tmp/update.sh && bash /tmp/update.sh
```

اللي بيحصل بالترتيب:
1. **نسخة احتياطية إجبارية** (`bench backup --with-files`) — لو فشلت، التحديث مابيبدأش.
2. `bench update` ثم `bench --site site1.local migrate` ثم `bench build` ثم restart للخدمات.
3. **فحص بعد التحديث:** الخدمات الأربعة شغالة، المنفذ 8000 بيرد 200، والتطبيقات موجودة.
4. **لو أي خطوة فشلت:** بيرجّع النسخة الاحتياطية تلقائيًا ويقولك إنه رجع للوضع السابق.
5. آمن لو اتشغل أكتر من مرة.

الملف: [`update-erpnext.sh`](update-erpnext.sh)

> **مهم — الفرع هو اللي بيحدد النسخة:** الريبو ده مربوط بفرع `version-15`، فكل التحديثات بتفضل جوه 15.x ومش بتنط لـ16 لوحدها. النقلة الكبيرة (15 → 16) قرار يدوي، وليها ريبو منفصل: [`erpnext-16`](https://github.com/saifelsheikh300/erpnext-16).

## التثبيت حسب البيئة

| البيئة | الملف | ملاحظات |
|---|---|---|
| **ويندوز 10/11 (WSL + Ubuntu)** | [`install-erpnext-wsl.sh`](install-erpnext-wsl.sh) | الأسهل والأسرع. بيجهّز WSL، systemd، والخدمات، وبيخلي السيرفر يقوم لوحده مع الجهاز. الشرح الكامل في [windows.md](windows.md) |
| **ويندوز 7 (VirtualBox + Ubuntu)** | [`install-bench-ubuntu.sh`](install-bench-ubuntu.sh) | جوه الـVM بتاعة أوبونتو. نفس السكربت اللي بيشتغل على أي أوبونتو. |
| **لينكس (Ubuntu 22.04/24.04)** | [`install-bench-ubuntu.sh`](install-bench-ubuntu.sh) | تثبيت مباشر على السيرفر. |
| **macOS** | [`install-bench-macos.sh`](install-bench-macos.sh) | للتجربة على الماك. |

بعد التثبيت: السايت بيبقى على <http://localhost:8000>، وبيانات الدخول بتتطبع في آخر التثبيت ومتنحفظة في `~/erpnext-passwords.txt`.

## إزاي تمسح كل حاجة وتبدأ من الأول

```bash
curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext-15/main/reset-erpnext.sh -o /tmp/reset.sh && bash /tmp/reset.sh
```

وعلى ويندوز (لو عايز تشيل التشغيل التلقائي بتاع WSL/VirtualBox): `reset-windows.ps1` من PowerShell.

## التشغيل التلقائي (الجهاز يفتح → ERPNext شغال)

الشرح الكامل في **[docs/autostart.md](docs/autostart.md)**. الأوامر باختصار:

| البيئة | التفعيل | الفحص | الإلغاء |
|---|---|---|---|
| **ويندوز 10/11 (WSL)** | جوه أوبونتو: `bash ~/enable-autostart.sh` ثم من PowerShell مرة واحدة `wsl --shutdown` | `bash ~/check-autostart.sh` أو `check-autostart.ps1` | `reset-windows.ps1` |
| **ويندوز 7 (VirtualBox)** | `powershell -ExecutionPolicy Bypass -File autostart-vbox.ps1 -VMName "ERPNext"` + تفعيل الخدمات جوه الـVM | `check-autostart.ps1` | نفس الأمر مع `-Remove` |
| **لينكس** | `sudo systemctl enable erpnext erpnext-redis erpnext-worker erpnext-scheduler` | `bash ~/check-autostart.sh` | `sudo systemctl disable ...` |

**لو مش شغال، شغّل الفحص الأول:**
```bash
bash ~/check-autostart.sh
```
بيقولك بالظبط: systemd شغال؟ ملف Startup موجود؟ كل خدمة enabled/active؟ المنفذ 8000 بيرد؟ — وجنب كل بند ناقص الحل بتاعه. مش محتاج تخمّن.
