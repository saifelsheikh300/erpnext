# الأعطال اللي ظهرت فعلًا، في مكان واحد

الملف ده مش دليل تثبيت. ده سجل لكل عطل حصل مع سيف وإحنا بنثبّت ERPNext، مرقّم، وكل عطل مكتوب بنفس الترتيب:

**الأعراض** اللي إنت شايفها، **السبب**، **الحل**، **أمر التحقق** اللي يتأكد إنه اتحل، و**البيئات** اللي بيحصل فيها:

- **ويندوز ٧ + VirtualBox:** أوبونتو جوه جهاز وهمي، بتوصلها من شاشة VirtualBox أو PuTTY.
- **ويندوز ١٠/١١ + WSL:** أوبونتو جوه ويندوز، بتفتحها من قائمة ابدأ.
- **لينكس:** أوبونتو على الجهاز نفسه.

الأوامر جوه أوبونتو واحدة في التلاتة؛ اللي بيختلف هو إزاي توصل للطرفية وإزاي الجهاز بيقوم.

---

## ١) الشريط العلوي (البار اللي فوق) مش ظاهر

**البيئات:** التلاتة.
**الأعراض:** الموقع بيفتح، الـWorkspaces والقوايم والفورم شغالة، بس الشريط اللي فيه البحث والجرس وصورة المستخدم مش موجود خالص. مفيش أي رسالة خطأ.
**السبب:** في Frappe v15 الشريط بيتبني في `desk.js` بشرط `frappe.boot.home_page !== "setup-wizard"`. لو الـsetup wizard ما اكتملش، القيمة بتفضل `setup-wizard` فالشريط ما بيتبنيش.
**الحل:**

```bash
cd ~/frappe/frappe-bench
bench --site site1.local execute frappe.db.set_default --kwargs "{'key':'desktop:home_page','value':'workspace'}"
bench --site site1.local execute frappe.db.set_value --kwargs "{'doctype':'Installed Application','name':'erpnext','fieldname':'is_setup_complete','value':1}"
bench --site site1.local clear-cache
```

وبعدها `Ctrl+Shift+R` في المتصفح. المثبّت الجديد بيعمل الخطوة دي لوحده، و`doctor.sh` بيكشفها ويصلّحها.
**أمر التحقق:** افتح الموقع، `F12` ← `Console`، اكتب `frappe.boot.home_page`؛ لازم يطلع `workspace` مش `setup-wizard`.

---

## ٢) `bench start` بيلف ويموت، والموقع بيرد ويقع

**البيئات:** التلاتة.
**الأعراض:** الخدمة بتقوم ثواني وتقع، و`systemctl status` بيوريك عداد إعادة تشغيل عالي (وصل ٧٩ مرة).
**السبب:** `bench start` بيموت كل حوالي ٨ ثواني، و`Restart=always` بيعيده، فالموقع بيبقى بيرد وبيقع.
**الحل:** الخدمة تشتغل `bench serve` مباشرة مش `bench start`. أمر واحد:

```bash
curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext-15/main/fix-services.sh | bash
```

**أمر التحقق:** `systemctl is-active erpnext` يطلع `active`، و`systemctl show erpnext -p ExecStart` ميبقاش فيه `bench start`.

---

## ٣) `No such option '--host'`

**البيئات:** التلاتة.
**الأعراض:**

```text
bench[1908]: Error: No such option '--host'. Did you mean '--port'?
erpnext.service: Main process exited, code=exited, status=2/INVALIDARGUMENT
```

**السبب:** أمر `bench serve --host 0.0.0.0 --port 8000` مرفوض على النسخة اللي عندك. الصح `bench serve --port 8000`، وهو بيسمع على كل الواجهات لوحده.
**الحل:**

```bash
curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext-15/main/fix-services.sh | bash
```

**أمر التحقق:** `systemctl show erpnext -p ExecStart | grep -c -- '--host'` لازم يطلع `0`.

---

## ٤) الريدس بيموت بعد إعادة التشغيل

**البيئات:** التلاتة.
**الأعراض:**

```text
Found left-over process 1234 (redis-server) in control group while starting unit. Ignoring.
```

وبعدها الموقع والـworker والـscheduler بيقفوا، والموقع مش بيفتح.
**السبب:** redis كان بيتشغّل من جوه خدمة `erpnext` نفسها، وsystemd بيموت أي عملية اتولدت جوه الوحدة لما تعيد تشغيلها.
**الحل:** redis في وحدة مستقلة `erpnext-redis` (`Type=forking`، بتشغّل `config/redis_queue.conf` و`config/redis_cache.conf`)، والموقع بيعتمد عليها بـ`Wants=` و`After=`. أمر واحد:

```bash
curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext-15/main/fix-services.sh | bash
```

**أمر التحقق:** `redis-cli -p 11000 ping` و`redis-cli -p 13000 ping` لازم يطلعوا `PONG`، و`systemctl is-active erpnext-redis` يطلع `active`.

---

## ٥) Drop-In قديم بيفرض الأمر الغلط

**البيئات:** التلاتة.
**الأعراض:** الوحدة مكتوبة صح، وبعدين برضه الخدمة بتقع بنفس الخطأ القديم.
**السبب:** أي ملف `/etc/systemd/system/erpnext.service.d/override.conf` قديم **بيغلب** ملف الوحدة الأصلي.
**الحل:** امسحه، وبعدها شغّل السكربت (هو بيمسحه لوحده برضه):

```bash
sudo rm -rf /etc/systemd/system/erpnext.service.d
curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext-15/main/fix-services.sh | bash
```

**أمر التحقق:** `ls /etc/systemd/system/erpnext.service.d` يطلع `No such file or directory`.

---

## ٦) الموقع مش بيفتح والخدمة مش قايمة

**البيئات:** التلاتة.
**الأعراض:** `http://localhost:8000` مش بيرد، و`systemctl is-active erpnext` بيطلع `inactive` أو `failed`.
**السبب:** واحد من التلاتة: redis مش شغال، أو MariaDB واقفة، أو الوحدة فيها أمر غلط.
**الحل:** الأول شوف اللوج، وبعدها السكربت:

```bash
sudo journalctl -u erpnext -n 30 --no-pager
curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext-15/main/fix-services.sh | bash
```

**أمر التحقق:** `systemctl is-active erpnext-redis erpnext erpnext-worker erpnext-scheduler` لازم يطلع أربع `active`، و`curl -I http://localhost:8000` يرجّع `200`.

---

## ٧) مجلد Startup رفض الملف بـAccess denied

**البيئات:** ويندوز ٧ (وويندوز ١٠/١١ لو استخدمت مجلد Startup).
**الأعراض:**

```text
Set-Content : Access to the path '...\Start Menu\Programs\Startup\ERPNext.vbs' is denied.
```

وأسوأ حاجة إن السطر اللي بعده ممكن يطبع `OK` وتفتكر إن كل حاجة تمام.
**السبب:** مجلد Startup محمي على ويندوز ٧، وأحيانًا محمي بسياسة من برنامج الحماية.
**الحل:** متكتبش في مجلد Startup. الملف في `C:\Users\<اسم-اليوزر-في-ويندوز>\ERPNext.vbs` والتشغيل التلقائي مفتاح في الريجستري `HKCU\Software\Microsoft\Windows\CurrentVersion\Run`. الخطوات الجاهزة في [windows7.md](windows7.md) خطوة ١٣.
**أمر التحقق:** `Test-Path "$env:USERPROFILE\ERPNext.vbs"` يرجّع `True`، و`(Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run').ERPNext` يرجّع مسار الملف.

---

## ٨) دوبل كليك على ملف التشغيل فتح النوت باد

**البيئات:** ويندوز ٧ (وويندوز ١٠/١١ لو عملت اختصار `.bat`).
**الأعراض:** الملف فتح في النوت باد بدل ما يشغّل الجهاز.
**السبب:** ويندوز مخبّي امتدادات الملفات، فالملف اتحفظ `ERPNext.bat.txt` أو `ERPNext.vbs.txt`.
**الحل:** امسح الملف واعمله بالأوامر الجاهزة في [windows7.md](windows7.md) خطوة ١٣ (بتكتبه من PowerShell، فمفيش امتداد غلط).
**أمر التحقق:** `Get-Item "$env:USERPROFILE\ERPNext.vbs"` يوريك `ERPNext.vbs` من غير `.txt`.

---

## ٩) الجهاز مش بيقوم ومفيش أي رسالة

**البيئات:** ويندوز ٧ + VirtualBox.
**الأعراض:** بتعمل دوبل كليك على ملف التشغيل، مفيش أي رسالة، والجهاز مش بيقوم.
**السبب:** الملف بيشتغل مخفي؛ الغالب إن الاسم اللي جواه مش مطابق لاسم الجهاز في VirtualBox.
**الحل:**

```powershell
"C:\Program Files\Oracle\VirtualBox\VBoxManage.exe" list vms
```

خد الاسم بالظبط وحطه في الملف، أو أعِد خطوة ١٣ لأنها بتقرا الاسم لوحدها.
**أمر التحقق:** الأمر فوق بيوريك الأسماء، والاسم في الملف لازم يطابق واحد منهم.

---

## ١٠) الجهاز بياخد ١٠ لـ١٢ دقيقة وبتحس إنه واقف

**البيئات:** ويندوز ٧ + VirtualBox.
**الأعراض:** بعد ما تشغّل الجهاز، الشاشة فاضية أو سودا، ومفيش أي حاجة بتحصل.
**السبب:** أوبونتو سيرفر جوه VirtualBox على جهاز ٤ جيجا بياخد **١٠ لـ١٢ دقيقة** لحد ما يوصل لشاشة الدخول. ده طبيعي مش عطل.
**الحل:** استنى. متقفلش الجهاز ومتعملش ريستارت في النص.
**أمر التحقق:** لما توصل لشاشة `login:` يبقى خلاص قام.

---

## ١١) لينك raw من جيت هاب بيفتح الملف كنص

**البيئات:** التلاتة.
**الأعراض:** `raw.githubusercontent.com` بيعرض الملف كنص في المتصفح بدل ما ينزّله.
**السبب:** ده سلوك raw العادي، مش خطأ.
**الحل:** استخدم لينك الـRelease للمثبت:

```text
https://github.com/saifelsheikh300/erpnext-15/releases/download/installer-latest/install-bench-ubuntu.sh
```

أو الأحسن: `curl -fsSL <اللينك> | bash` جوه أوبونتو، ومش محتاج تنزيل من المتصفح أصلًا.
**أمر التحقق:** `curl -sIL -o /dev/null -w '%{http_code}' <اللينك>` لازم يطلع `200`.

---

## ١٢) أي أمر فيه `/home/saif` بيفشل

**البيئات:** التلاتة.
**الأعراض:** الأوامر اللي فيها مسار ثابت لليوزر بترجع `No such file or directory`.
**السبب:** اسم اليوزر على جهازك مش `saif`.
**الحل:** استخدم `$HOME` و`$(id -u)`. المثبتات في الريبو متعدّلة خلاص وبتستخدم `$HOME` و`$USER`.
**أمر التحقق:** `grep -c '/home/saif' ~/install-bench-ubuntu.sh` لازم يطلع `0`.

---

## ١٣) `Unit file ssh.service does not exist`

**البيئات:** التلاتة.
**الأعراض:** `sudo systemctl enable --now ssh` بيرفض بعد تثبيت `openssh-server` على طول.
**السبب:** systemd لسه مش قاري ملفات الوحدات الجديدة.
**الحل:**

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now ssh
```

**أمر التحقق:** `systemctl is-enabled ssh` يطلع `enabled`.

---

## ١٤) `Invalid operation install-y`

**البيئات:** التلاتة.
**الأعراض:** `E: Invalid operation install-y`.
**السبب:** ناقصة مسافة بين `install` و`-y`.
**الحل:** `sudo apt install -y openssh-server`.
**أمر التحقق:** `which sshd` يرجّع مسار.

---

## ١٥) الباسوردات اتكتبت في شات أو تيليجرام

**البيئات:** التلاتة.
**الأعراض:** ملف `~/erpnext-passwords.txt` أو باسورد الأدمن اتنسخ في رسالة أو صورة.
**السبب:** أي حد شاف الرسالة بقى معاه الباسورد.
**الحل:** غيّر باسورد الأدمن فورًا من جوه النظام (صورة المستخدم ← Settings ← Change Password)، وامسح الرسالة، وبعدها امسح الملف لو مش محتاجه:

```bash
rm -f ~/erpnext-passwords.txt
```

**أمر التحقق:** جرّب تدخل بالباسورد القديم؛ لازم يرفض.

---

## ١٦) الموقع بيسمع على `127.0.0.1` بس

**البيئات:** التلاتة.
**الأعراض:** الموقع بيفتح على الجهاز نفسه، لكن الموبايل أو Tailscale مش بيوصل.
**السبب:** الخدمة بتسمع على localhost بس، أو `bench serve` اشتغل بفلاج غلط.
**الحل:**

```bash
curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext-15/main/fix-services.sh | bash
```

**أمر التحقق:** `ss -ltn | grep 8000` لازم يوريك `0.0.0.0:8000` أو `*:8000`، مش `127.0.0.1:8000`.

---

## ١٧) الاسترجاع: ملفات ناقصة أو الموقع مش موجود

**البيئات:** التلاتة.
**الأعراض:** السكربت بيقف بـ«مش لاقي أي ملف نسخة احتياطية»، أو «الموقع … مش موجود».
**السبب:** الملفات مش في `~/backups`، أو السايت لسه ما اتعملش على الجهاز الجديد.
**الحل:**

```bash
mkdir -p ~/backups && ls -l ~/backups
cd ~/frappe/frappe-bench && bench new-site site1.local
curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext-15/main/restore-backup.sh | bash
```

**أمر التحقق:** السكربت بيطبع في الآخر عدد الأصناف والعملاء. التفاصيل في [restore.md](restore.md).

---

## ١٨) `bench build` وقع بسبب الرام

**البيئات:** ويندوز ٧ + VirtualBox (وأي جهاز بـ٤ جيجا).
**الأعراض:** البناء بيقف في النص، أو النظام بيقتل العملية.
**السبب:** الذاكرة قليلة (OOM).
**الحل:** اقفل أي برنامج تاني على ويندوز، وبعدها:

```bash
cd ~/frappe/frappe-bench && bench build
```

**أمر التحقق:** الأمر بيخلص من غير `Killed`.

---

## ١٩) Tailscale: Serve ولا Funnel؟

**البيئات:** التلاتة.
**الأعراض:** مش عارف تخلي الموقع متاح على الشبكة بس، ولا على النت كله.
**السبب:** الاتنين أوامر مختلفين.
**الحل:**

```bash
sudo tailscale serve --bg 8000    # الشبكة بتاعتك بس
sudo tailscale funnel --bg 8000   # على النت (لينك عام)
sudo tailscale funnel --bg off    # اقفل الفتح العام
```

**أمر التحقق:** `tailscale serve status` و`tailscale funnel status` بيوريك الحالة الحالية.

---

## ٢٠) نسيت تركيب ملف الأوبونتو، أو رسالة remove the installation medium

**البيئات:** ويندوز ٧ + VirtualBox.
**الأعراض:** الجهاز بيقلع ومفيش حاجة، أو بعد التثبيت بتظهر رسالة `Please remove the installation medium`.
**السبب:** ملف الـISO مش متوصّل، أو لسه متوصّل بعد ما التثبيت خلص.
**الحل:** **Settings ← Storage ← Controller IDE ← Empty ← أيقونة الاسطوانة ← Choose a disk file**. وبعد التثبيت: **Devices ← Optical Drives ← Remove disk from virtual drive** ثم `Enter`.
**أمر التحقق:** بعد الدخول `lsblk` مش هيوريك قرص الـISO.

---

**مش لاقي عطل شبه مشكلتك؟** الأعطال التفصيلية لكل بيئة في [windows7.md](windows7.md) و[windows.md](windows.md) و[linux.md](linux.md)، والاسترجاع في [restore.md](restore.md).
