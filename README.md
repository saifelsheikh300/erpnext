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

**اللي هينزل في الآخر:** ERPNext v15 شغال على `http://localhost:8000`، وتطبيق `easyorders_bridge` مركّب عليه، والموقع بيقوم لوحده كل ما تفتح الجهاز.

**الطريق المعتاد:** [windows.md](windows.md) فيه كل حاجة: تثبيت WSL وأوبونتو، وبعدها التثبيت بالسكريبت بأمر واحد. ولو السكريبت فشل، الخطوات اليدوية كلها في [manual.md](manual.md)، وبتشتغل على ويندوز ولينكس.

## النسخ الاحتياطي إلى Google Drive

في المرحلة 14، قبل خطوة Tailscale الأخيرة، يجهّز المثبّت اتصال Google Drive ويجرب نسخة كاملة. أول مرة، أنشئ في `rclone config` اتصالًا باسم `gdrive` ونوع `drive`، ثم أكمل تسجيل الدخول. إعداد OAuth يبقى محليًا في `~/.config/rclone/rclone.conf`. لو Google رفض العميل المشترك، اتبع خطوات OAuth المخصصة التي يطبعها المثبّت.

في ERPNext افتح شاشة **Backup Settings**. الإعداد الافتراضي مفعّل، الساعة 02:30 بتوقيت `Africa/Cairo`، كل 24 ساعة، الاحتفاظ بآخر 7 مجموعات نسخ مكتملة، ومجلد Drive باسم `ERPNext Backups`. من الشاشة تقدر تغيّر الوقت والمنطقة الزمنية والفاصل والعدد والمجلد، وتشوف وقت آخر نسخة ناجحة. لا تُحذف النسخ الأقدم إلا بعد رفع النسخة الجديدة والتحقق منها. تفاصيل الإعداد اليدوي وإعادة المحاولة في [manual.md، المرحلة 14](manual.md#المرحلة-١٤-إعداد-النسخ-الاحتياطي-اليومي-إلى-google-drive).

## الملفات في الريبو

| الملف | إيه فيه |
| --- | --- |
| `README.md` | الملف ده، صفحة واحدة للاختيار |
| `windows.md` | كل حاجة ويندوز: WSL وأوبونتو، والتثبيت بالسكريبت |
| `windows7.md` | ويندوز ٧: فيرتوال بوكس وأوبونتو، بلينكات التحميل |
| `linux.md` | لينكس: أوبونتو مباشرة، والتثبيت بالسكريبت |
| `manual.md` | الخطوات اليدوية كلها (المرحلة ٢ لحد ١٥)، على أي جهاز |
| `uninstall.md` | المسح لكل حالة، مع التأكد إنه اتمسح |
| `install-erpnext-wsl.sh` | السكربت بتاع ويندوز (WSL2)، 15 مرحلة |
| `install-bench-ubuntu.sh` | السكربت بتاع لينكس (أوبونتو 22.04 و24.04)، نفس الـ15 مرحلة |
| `install-bench-macos.sh` | قديم وغير مدعوم (فيه hrms و`git clone`) |
| `install/erpnext.service` | ملف خدمة systemd اللي بتشغّل الموقع |
| `install/start-erpnext.sh` | تشغيل يدوي بديل لو systemd مش شغال |
| `install/start-erpnext-on-logon.vbs` | يفتح WSL مخفي عند تسجيل الدخول في ويندوز |
| `customizations/apps/easyorders_bridge/` | تطبيق EasyOrders كامل |
| `SETUP.md` و`CHANGES.md` و`docker-compose.yml` | مراجع ونسخة Docker، مش جزء من المسار |

## حالة التجربة

اللي **اتجرب فعلًا** على جهاز ويندوز حقيقي (WSL2، أوبونتو 24.04) في ليلة 21 و22 ديسمبر 2026: حزم أوبونتو، MariaDB و Redis و cron، node 18 و yarn، uv و bench 5.32، تنزيل ZIP لـ frappe و erpnext وفكّه و`bench init --frappe-path`، `new-site`، `install-app erpnext`، `install-app easyorders_bridge`، `migrate` و`build`، وخدمة systemd اسمها `erpnext` قامت لوحدها ودخلت بحساب Administrator.

اللي **مش متجرب**: أوامر ويندوز نفسها (`wsl --install`، `wsl --unregister`، `.wslconfig`)، وسكربت لينكس (اتجرب ببيئة أوامر وهمية بس)، والماك (مش مدعوم). السكربتين اتجربوا كاملين على بيئة فيها أوامر وهمية بدل apt و bench و MariaDB و systemd: الترتيب، والاستئناف، وحقن `hooks.py`، وملف الخدمة، والملخص.
