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

**الطريق المعتاد:** [windows.md](windows.md) فيه كل حاجة: تثبيت WSL وأوبونتو، وبعدها التثبيت بالسكريبت بأمر واحد. ولو السكريبت فشل، الخطوات اليدوية كلها في [manual.md](manual.md)، وبتشتغل على ويندوز ولينكس. على ويندوز، المثبّت يجهّز ملف التشغيل التلقائي بنفسه.

## النسخ الاحتياطي

النسخ الاحتياطي محلي على الجهاز كل 12 ساعة، مع الاحتفاظ بآخر 7 نسخ.

Dropbox اختياري: افتح **Dropbox Settings** ثم **Allow Dropbox Access** ووافق بحسابك.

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
