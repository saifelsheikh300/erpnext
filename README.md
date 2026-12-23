**الريبو:** <https://github.com/saifelsheikh300/erpnext>

# ERPNext v15: من أين تبدأ

الملف ده صفحة واحدة بس: بيقولك تفتح أنهي ملف. مفيش خطوات تثبيت جواه.

| إنت في أنهي حالة | افتح |
| --- | --- |
| جهاز ويندوز 10 أو 11، وعايز تثبت ERPNext | [windows.md](windows.md) |
| جهاز ويندوز ٧ | [windows7.md](windows7.md) |
| جهاز لينكس (أوبونتو) | [linux.md](linux.md) |
| السكريبت فشل، أو عايز تعمل التثبيت بإيدك خطوة بخطوة | [manual.md](manual.md) |
| عايز تمسح حاجة: أوبونتو، ERPNext، أو WSL نفسها | [uninstall.md](uninstall.md) |
| عندك نسخة احتياطية وعايز ترجّعها على جهاز جديد | [restore.md](restore.md) |

**اللي هينزل في الآخر:** ERPNext v15 شغال على `http://localhost:8000`، وتطبيق `easyorders_bridge` مركّب عليه، والموقع بيقوم لوحده كل ما تفتح الجهاز. النسخ الاحتياطي بيتظبط بعد كده من جوه البرنامج (Backup Settings).

**الطريق المعتاد:** [windows.md](windows.md) فيه كل حاجة: تثبيت WSL وأوبونتو، وبعدها التثبيت بالسكريبت بأمر واحد. ولو السكريبت فشل، الخطوات اليدوية كلها في [manual.md](manual.md)، وبتشتغل على ويندوز ولينكس. على ويندوز، المثبّت يجهّز ملف التشغيل التلقائي بنفسه.

## لينكس / ويندوز ٧ — مسار التثبيت

الطريق واحد في الحالتين: أوبونتو الأول، وبعدها السكريبت.

| الحالة | الخطوات |
| --- | --- |
| أوبونتو 22.04 أو 24.04 على الجهاز | [linux.md](linux.md): نزّل السكريبت وشغّله |
| ويندوز ٧ | [windows7.md](windows7.md): فيرتوال بوكس وأوبونتو خطوة بخطوة، وبعدها ارجع لـ[linux.md](linux.md) وكمّل من الجزء ١ |

**السكريبت بيبدأ من المحطة ٣.** يعني بيفترض إن أوبونتو شغال وفيه نت، وبعدها بيعمل الباقي لوحده: الحزم، الخدمات، bench، الموقع، التطبيقات، الخدمة، ولينك الموبايل.

### محطات السكريبت (١٦)

| # | المحطة | يقابل في [manual.md](manual.md) |
| --- | --- | --- |
| 0 | فحص الجهاز | — |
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
| 15 | الفحص الذاتي النهائي | — |
| 16 | الملخص | — |

المحطتين ١٥ و١٦ زيادة على اليدوي: الأولى بتفحص اللي اتعمل وتقولك أي بند محتاج إيدك، والتانية ملخص بالباسوردات والروابط. السكريبت آمن يتشغّل أكتر من مرة، وبيكمّل من اللي وقف عنده.

## النسخ الاحتياطي

**النسخ الاحتياطي مش خطوة تثبيت.** بيتظبط من جوه البرنامج نفسه، والسكريبت مش بيلمسه:

- **Tools ← Backup** (نفس صفحة Backup Settings): علّم على **Backup with files**، واختار **Backup Frequency**، و**Take Backup** لنسخة فورية.
- **Settings ← Dropbox Settings** ثم **Allow Dropbox Access**: لو عايز نسخة على Dropbox كمان.

**التفاصيل الكاملة** — مكان الملفات، واللي بيوصل Dropbox واللي مش بيوصل، وخطوات الاسترجاع والأعطال: [docs/BACKUP-RESTORE.md](docs/BACKUP-RESTORE.md).

**ترجّع النسخة على جهاز جديد؟** الأمر الواحد والخطوات كلها في [restore.md](restore.md).

## الملفات في الريبو

| الملف | إيه فيه |
| --- | --- |
| `README.md` | الملف ده، صفحة واحدة للاختيار |
| `windows.md` | كل حاجة ويندوز: WSL وأوبونتو، والتثبيت بالسكريبت |
| `windows7.md` | ويندوز ٧: الدليل الكامل — VT-x، فيرتوال بوكس، إعدادات الـVM، Ubuntu Server، swap، المثبّت، والأعطال |
| `linux.md` | لينكس: أوبونتو مباشرة، والتثبيت بالسكريبت |
| `manual.md` | الخطوات اليدوية كلها (المرحلة ٢ لحد ١٥)، على أي جهاز |
| `uninstall.md` | المسح لكل حالة، مع التأكد إنه اتمسح |
| `restore.md` | رجّع نسخة احتياطية على جهاز جديد: الملفات التلاتة، الأمر الواحد، والفرق بين الاسترجاع والاستيراد |
| `install-erpnext-wsl.sh` | السكربت بتاع ويندوز (WSL2)، ١٦ محطة |
| `install-bench-ubuntu.sh` | السكربت بتاع لينكس (أوبونتو 22.04 و24.04)، نفس الـ١٦ محطة |
| `install-bench-macos.sh` | قديم وغير مدعوم (فيه hrms و`git clone`) |
| `install/erpnext.service` | ملف خدمة systemd اللي بتشغّل الموقع |
| `install/start-erpnext.sh` | تشغيل يدوي بديل لو systemd مش شغال |
| `install/start-erpnext-on-logon.vbs` | يفتح WSL مخفي عند تسجيل الدخول في ويندوز |
| `.devcontainer/` | تشغيل ERPNext على Codespaces: `devcontainer.json` و`setup-demo.sh` |
| `customizations/` | كل تخصيصاتنا: تطبيقات `plex_theme` و`easyorders_bridge` وغيرها، و`install_customizations.sh`، و`doctor.sh`، و`tune-performance.sh` |
| `integration-api.md` | دليل التكامل للمبرمج (بيظهر جوه النظام كمان) |
| `docs/BACKUP-RESTORE.md` | النسخ الاحتياطي والاسترجاع: الظبط، مكان الملفات، الرجوع، والأعطال (بيظهر جوه النظام كمان) |
| `restore-backup.sh` | سكربت استرجاع نسخة احتياطية بأمر واحد من غير أي قراءة من الترمينال |
| `api-smoke-test.sh` | اختبار سريع لواجهة ERPNext API على سايت شغال |
| `SETUP.md` و`CHANGES.md` و`docker-compose.yml` | مراجع ونسخة Docker، مش جزء من المسار |

## حالة التجربة

اللي **اتجرب فعلًا** على جهاز ويندوز حقيقي (WSL2، أوبونتو 24.04) في ليلة 21 و22 ديسمبر 2026: حزم أوبونتو، MariaDB و Redis و cron، node 18 و yarn، uv و bench 5.32، تنزيل ZIP لـ frappe و erpnext وفكّه و`bench init --frappe-path`، `new-site`، `install-app erpnext`، `install-app easyorders_bridge`، `migrate` و`build`، وخدمة systemd اسمها `erpnext` قامت لوحدها ودخلت بحساب Administrator.

اللي **مش متجرب**: أوامر ويندوز نفسها (`wsl --install`، `wsl --unregister`، `.wslconfig`)، وسكربت لينكس (اتجرب ببيئة أوامر وهمية بس)، والماك (مش مدعوم). السكربتين اتجربوا كاملين على بيئة فيها أوامر وهمية بدل apt و bench و MariaDB و systemd: الترتيب، والاستئناف، وحقن `hooks.py`، وملف الخدمة، والملخص.

## لو حصلت مشكلة

### لو قفلت أوبونتو والسيرفر وقف

اعرض حالة الخدمة:

```bash
sudo systemctl status erpnext --no-pager
```

أعد تشغيل الخدمة:

```bash
sudo systemctl restart erpnext
```

تأكد إن الخدمة شغالة:

```bash
sudo systemctl is-active erpnext
```

### لو عملت restart للجهاز والبرنامج ما فتحش

تأكد إن ملف التشغيل التلقائي موجود:

```bash
ls -l "/mnt/c/Users/kanare/AppData/Roaming/Microsoft/Windows/Start Menu/Programs/Startup/start-erpnext-on-logon.vbs"
```

لو الملف مش موجود، اكتبه في مجلد Startup:

```bash
printf 'Set sh = CreateObject("WScript.Shell")\r\nsh.Run "wsl.exe -u root --exec sleep infinity", 0, False\r\n' > "/mnt/c/Users/kanare/AppData/Roaming/Microsoft/Windows/Start Menu/Programs/Startup/start-erpnext-on-logon.vbs"
```

شغّل الخدمة:

```bash
sudo systemctl start erpnext
```

### لو النت فصل والبرنامج مش شغال

اختبر الاتصال بالإنترنت:

```bash
ping -c 2 google.com
```

أعد تشغيل الخدمة:

```bash
sudo systemctl restart erpnext
```

اختبر إن الموقع بيرد محليًا:

```bash
curl -I http://localhost:8000
```

### لو عايز تشوف سجل الخدمة

اعرض آخر 50 سطرًا من السجل:

```bash
sudo journalctl -u erpnext -n 50 --no-pager
```

### لو عايز تتأكد إن الخدمة بتقوم تلقائيًا

اعرض إعداد التشغيل التلقائي:

```bash
sudo systemctl is-enabled erpnext
```
