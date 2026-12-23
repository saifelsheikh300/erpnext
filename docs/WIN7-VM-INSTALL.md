**الريبو:** <https://github.com/saifelsheikh300/erpnext>

# ويندوز ٧: تثبيت ERPNext في Ubuntu Server داخل VirtualBox

الدليل ده للمسار الفعلي على جهاز **Windows 7 ‏64-bit** برام 4 جيجا. بنشغّل ERPNext في **Ubuntu Server** من غير واجهة رسومية، جوه جهاز افتراضي اسمه `ERPNext`، ونفتح النظام من كروم على ويندوز.

**قبل ما تبدأ:** Windows 7 وVirtualBox 6.1 مش مدعومين رسميًا ولا بياخدوا تحديثات أمان حديثة. استخدمهم للتشغيل المحلي بس، ومتفتحش منفذ النظام على الإنترنت.

## ١. اختبار VT-x قبل أي حاجة

المحاكاة الافتراضية (VT-x للإنتل أو AMD-V لـAMD) لازم تكون مفعّلة، وإلا VirtualBox مش هيقدر يشغّل الجهاز أصلًا.

افتح **Start** واكتب `cmd`، وبعدين نفّذ:

```bat
wmic cpu get name,VirtualizationFirmwareEnabled
```

النتيجة فيها عمودين: اسم المعالج، و`VirtualizationFirmwareEnabled`.

| النتيجة | معناها | تعمل إيه |
| --- | --- | --- |
| `TRUE` | المحاكاة مفعّلة | كمّل على طول، مفيش أي إعداد BIOS مطلوب |
| `FALSE` | المحاكاة مقفولة من الـBIOS | لازم تدخل BIOS وتفعّل **Intel VT-x** أو **AMD-V** (اسمها ساعات `Virtualization Technology` أو `SVM Mode`) |
| الأمر بيرجع رسالة خطأ | `wmic` مش موجود أو مقطوع | جرّب من **Start → Run** تكتب `wmic` وتشوف، أو كمّل وجرّب تشغيل الـVM — لو المحاكاة مقفولة VirtualBox هيقولك بنفسه |

**إعداد الـBIOS ده هو الإعداد الوحيد اللي محتاج BIOS.** باقي الحاجات كلها بتتظبط من جوه ويندوز وVirtualBox.

لو المحاكاة مقفولة، VirtualBox بيطلع رسالة زي دي لما تشغّل الجهاز:

```text
VT-x is disabled in the BIOS for all CPU modes (VERR_VMX_MSR_ALL_VMX_DISABLED)
```

أو:

```text
This kernel requires an x86-64 CPU, but only detected an i686 CPU.
```

الاتنين معناهم واحد: المحاكاة مقفولة. اقفل الجهاز، دخل BIOS (غالبًا **F2** أو **Del** أو **F10** وقت التشغيل)، فعّل الخيار، احفظ، وارجع.

## ٢. نزّل VirtualBox 6.1.44

**متستخدمش VirtualBox 7** — مش بيشتغل على ويندوز ٧ كـhost خالص. و**6.1.46 فيها مشاكل BSOD** على ويندوز ٧ 64-bit.

> **ملاحظة مهمة:** النسخة **6.1.45 مش موجودة** في أرشيف أوراكل الرسمي (بين 6.1.44 و6.1.46 مفيش حاجة). فالمستخدم هنا **6.1.44** — آخر نسخة 6.1 قبل 6.1.46 اللي فيها مشكلة الـBSOD. [صفحة نسخ 6.1 القديمة](https://www.virtualbox.org/wiki/Download_Old_Builds_6_1) فيها كل النسخ المتاحة للتأكد.

1. [تنزيل VirtualBox 6.1.44 لويندوز — ملف التثبيت، حوالي 107 ميجا](https://download.virtualbox.org/virtualbox/6.1.44/VirtualBox-6.1.44-156814-Win.exe)
2. [تنزيل Extension Pack — اختياري، حوالي 11 ميجا، بيدي دعم USB 2.0/3.0](https://download.virtualbox.org/virtualbox/6.1.44/Oracle_VM_VirtualBox_Extension_Pack-6.1.44-156814.vbox-extpack)
3. افتح ملف التثبيت، وكمّل **Next** ثم **Install**. وافق على تثبيت تعريف الشبكة لما يسألك — ممكن الإنترنت يفصل ثواني وقتها.
4. لو طلب إعادة تشغيل ويندوز، اعملها قبل ما تكمل.
5. لو نزّلت Extension Pack: افتح VirtualBox، **File → Preferences → Extensions**، واضغط **+** واختار الملف.

> باقي الملفات (منها ISO الـGuest Additions المطابق) في [مجلد 6.1.44 الرسمي](https://download.virtualbox.org/virtualbox/6.1.44/).

## ٣. نزّل Ubuntu Server 24.04

[تنزيل Ubuntu Server 24.04.5 لـ64-bit (حوالي 3.8 جيجا)](https://releases.ubuntu.com/24.04/ubuntu-24.04.5-live-server-amd64.iso)

ده **Ubuntu Server** مش Desktop. ما تختارش أي ملف فيه كلمة `desktop` — إحنا مش عايزين واجهة رسومية.

## ٤. نزّل ملف المثبّت وانقله للـVM

المثبّت في جذر الريبو واسمه `install-bench-ubuntu.sh`.

1. نزّله (أو انسخه من فلاشة) وحطه في مجلد على ويندوز، مثلًا `C:\ERPNext-Transfer`.
2. في VirtualBox، **Settings → Shared Folders**، أضف المجلد ده باسم `erpnext-share`، وعلّم **Auto-mount** و**Make Permanent**.

## ٥. أنشئ الجهاز الافتراضي

| الإعداد | القيمة |
| --- | --- |
| الاسم | `ERPNext` |
| النوع / الإصدار | Linux / **Ubuntu (64-bit)** |
| الذاكرة | **2560 ميجا** |
| المعالجات | **2 CPU** (Settings → System → Processor) |
| القرص | جديد، **VDI**، **Dynamically allocated**، **30–40 جيجا** (35 جيجا رقم مريح) |
| الشبكة | **NAT** على Adapter 1 |

ما ترفعش الذاكرة فوق 2560 على جهاز 4 جيجا، لأن ويندوز نفسه محتاج الجزء الباقي.

**Port Forwarding** (Settings → Network → Adapter 1 → Advanced → Port Forwarding):

| الخانة | القيمة |
| --- | --- |
| Name | `ERPNext` |
| Protocol | TCP |
| Host IP | `127.0.0.1` |
| Host Port | `8000` |
| Guest IP | فاضي |
| Guest Port | `8000` |

القاعدة دي هي اللي بتخلي كروم على ويندوز يفتح `http://localhost:8000`، من غير ما نعرّض النظام للشبكة.

## ٦. ثبّت Ubuntu Server

1. شغّل الجهاز، واختار ملف ISO لما يطلبه.
2. **Try or Install Ubuntu Server**.
3. اللغة **English**، والكيبورد **English (US)**.
4. نوع التثبيت: **Ubuntu Server** العادي — **مش** minimized.
5. الشبكة: سيب DHCP زي ما هو.
6. Proxy: فاضي. Mirror: الافتراضي.
7. التخزين: **Use an entire disk**، وتأكد إن القرص هو قرص الـVM (30–40 جيجا).
8. الملف الشخصي: الاسم واسم المستخدم **`saif`**، واسم الجهاز `erpnext`، وكلمة مرور قوية.
9. **SSH Setup: علّم على `Install OpenSSH server`** — ده اللي بيخليك تدخل على الـVM من ويندوز لو الشاشة اتقفلت أو الكيبورد باظ.
10. Featured Server Snaps: مفيش، **Done**.
11. عند **Reboot Now** اضغط Enter، ولو طلب إزالة وسيط التثبيت: **Devices → Optical Drives → Remove disk from virtual drive**.
12. سجّل الدخول بـ`saif`.

## ٧. سوّاب 4 جيجا swap قبل التثبيت

الـVM عنده 2.5 جيجا رام بس، وبناء الواجهة ممكن يقع من غير swap. **اعمل الخطوة دي قبل تشغيل المثبّت:**

```bash
sudo fallocate -l 4G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile
```

خلّيه يشتغل تلقائيًا بعد أي إعادة تشغيل:

```bash
echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab
```

اتأكد إنه شغال:

```bash
free -h
swapon --show
```

المفروض تشوف 4 جيجا swap في الاتنين. لو `free -h` مش عارفها، ثبّت الحزمة: `sudo apt install -y procps`.

## ٨. اربط المجلد المشترك وشغّل المثبّت

```bash
sudo apt update
sudo apt install -y virtualbox-guest-utils
sudo mkdir -p /mnt/hostshare
sudo mount -t vboxsf -o uid=$(id -u saif),gid=$(id -g saif) erpnext-share /mnt/hostshare
cp /mnt/hostshare/install-bench-ubuntu.sh ~/install-bench-ubuntu.sh
ls -lh ~/install-bench-ubuntu.sh
```

لو ظهر `vboxsf` غير معروف: **Devices → Insert Guest Additions CD Image**، وثبّت الـISO المطابق لـ6.1.44 من [مجلد 6.1.44](https://download.virtualbox.org/virtualbox/6.1.44/)، وبعدها أعد تشغيل Ubuntu وجرّب تاني.

شغّل المثبّت من حساب `saif` (مش root):

```bash
bash ~/install-bench-ubuntu.sh
```

سيبه يكمل، وما تقفلش الطرفية. على جهاز 4 جيجا التثبيت ممكن ياخد ساعات. في الآخر دور على رسالة نجاح أو تقرير `doctor.sh`، وبيانات الدخول بتتحفظ في:

```text
~/erpnext-passwords.txt
```

ده فيه كلمات مرور النظام — ما تبعتهوش لحد وما ترفعهوش على الريبو.

## ٩. افتح البرنامج من ويندوز

1. `sudo reboot` جوه Ubuntu، واستنى **3 دقايق** بعد ما يرجع.
2. على ويندوز افتح كروم واكتب: `http://localhost:8000`
3. سجّل الدخول بـ`Administrator` وكلمة المرور اللي طبعها المثبّت.

مش شغال؟ راجع إن الـVM شغال، وإن قاعدة Port Forwarding موجودة، وجوّه Ubuntu نفّذ:

```bash
curl -I http://localhost:8000
```

لو ده بيرجع 200 من جوه والبراوزر مش شايف حاجة، المشكلة في port forwarding. لو ده كمان مش بيرجع، الخدمة نفسها واقفة — شوف قسم الأعطال تحت.

## ١٠. لو الرام ضاقت أو البناء وقع (OOM)

علامات المشكلة: `Killed` وسط `bench build`، أو `Cannot allocate memory`، أو الجهاز بقى بطيء جدًا، أو الـVM قفل فجأة.

اتعامل بالترتيب ده:

1. **اتأكد إن الـswap شغال.** `free -h` و`swapon --show`. لو مفيش swap، نفّذ خطوات القسم ٧.
2. **اقفل أي حاجة شغالة على ويندوز**: المتصفحات، واتساب، أي برنامج مش محتاجه. سيب للـVM أكبر رام ممكنة.
3. **شغّل المثبّت تاني**: `bash ~/install-bench-ubuntu.sh` — هو مصمم يكمّل من المحطة اللي وقف عندها، مش من الأول.
4. **لو وقع في `bench build` بالتحديد**، جرّبه لوحده وبعد ما تقفل كل حاجة:
   ```bash
   cd ~/frappe/frappe-bench && bench build
   ```
5. **زوّد الرام مؤقتًا** بس لو ويندوز عنده مساحة: اقفل الـVM، Settings → System، خلّي الذاكرة 3072 ميجا، وشغّله، وكمّل. بعد ما تخلص رجّعها 2560.
6. **آخر حل:** ثبّت على جهاز تاني (ويندوز 10 أو لينكس) واستخدم كروم على ويندوز ٧ كشاشة بس، وافتح `http://<ip-الجهاز-التاني>:8000`. مش لازم الخادم والشاشة يكونوا نفس الجهاز.

**متزوّدش الرام فوق 2560 على جهاز 4 جيجا من غير ما تقفل ويندوز نفسه** — ويندوز هيعمل swap على القرص والجهاز هيبقى أبطأ من الأول.

## ١١. تشغيل الجهاز تلقائيًا مع ويندوز

1. **Win+R** واكتب `shell:startup` ثم Enter.
2. في المجلد: **New → Shortcut**، والصق المسار ده:

```text
"C:\Program Files\Oracle\VirtualBox\VBoxManage.exe" startvm "ERPNext" --type headless
```

3. سمّ الاختصار `ERPNext Server`، **Finish**.

بعد تسجيل الدخول استنى **3 دقايق** قبل ما تفتح المتصفح.

## ١٢. فحص الأعطال بـdoctor.sh

```bash
bash ~/src/erpnext-main/customizations/doctor.sh \
  --site site1.local \
  --bench ~/frappe/frappe-bench \
  --port 8000
```

للفحص من غير إصلاح: زوّد `--no-repair`. الفحص ممكن يستنى لحد 5 دقايق بعد إعادة التشغيل قبل ما يعتبر الخدمة فاشلة. اقرأ اللي بيطبعه واحتفظ بيه لو طلبت مساعدة.

## ١٣. أعطال شائعة

| المشكلة | السبب | الحل |
| --- | --- | --- |
| `VT-x is disabled` أو `i686 CPU` | المحاكاة مقفولة | فعّل VT-x / AMD-V من الـBIOS (القسم ١) |
| ويندوز بيعمل restart أو شاشة زرقاء عند تشغيل الـVM | مشكلة معروفة في 6.1.46 على ويندوز ٧ | استخدم **6.1.44** |
| VirtualBox نفسه مش بيفتح | فحص hardening فشل | راجع القسم ١٤ |
| `vboxsf` غير معروف | Guest Additions مش متثبتة | **Devices → Insert Guest Additions CD Image** |
| الصفحة مش بتفتح على `localhost:8000` | الـVM واقف أو port forwarding ناقص | شغّل الـVM، وراجع قاعدة الـ8000 |
| `Killed` أثناء `bench build` | الرام خلصت | القسم ١٠ |
| `Site site1_local not found` | كتبت اسم الملف بدل اسم الموقع | استخدم `site1.local` بالنقطة |

## ١٤. لو VirtualBox ما اشتغلش خالص

- جرّب **VirtualBox 6.1.44** بالظبط، وشيل أي نسخة 7 متبقية قبل التثبيت.
- اتأكد إن برنامج الحماية مش حاذف ملفات VirtualBox، وحدّث تعريفات ويندوز المتاحة. ما تعطّلش الحماية عشوائيًا.
- البديل: **VMware Workstation Player 15.5** — دعم VMware ذكر إن 15.5 بيدعم ويندوز ٧ كمضيف. قديم برضه، ومن غير تحديثات أمان حديثة.
- البديل الأخير: الخادم على جهاز تاني (ويندوز 10 أو لينكس)، والمتصفح على ويندوز ٧. من المتصفح افتح `http://<ip-الخادم>:8000` جوه الشبكة المحلية.

## ١٥. الإنترنت ومن غيره

- الإنترنت مطلوب وقت التثبيت (Ubuntu والحزم ومكونات ERPNext).
- بعد التثبيت، كروم على نفس الجهاز بيفتح `http://localhost:8000` حتى لو النت فصل، بشرط ويندوز والـVM شغالين.
- الوصول من موبايل أو جهاز تاني جوه الشبكة محتاج IP الجهاز وإعداد الشبكة. الوصول من بره البيت محتاج إعداد آمن منفصل — **متفتحش منفذ 8000 على الإنترنت**.
- النسخ الاحتياطي على Dropbox مش بيشتغل والنت فاصل. النسخ المحلي شغال عادي. التفاصيل في [BACKUP-RESTORE.md](BACKUP-RESTORE.md).

## روابط مرجعية

- [VirtualBox 6.1.44 — مجلد الملفات الرسمي](https://download.virtualbox.org/virtualbox/6.1.44/)
- [VirtualBox — نسخ 6.1 القديمة](https://www.virtualbox.org/wiki/Download_Old_Builds_6_1)
- [VirtualBox 6.1: إعدادات الشبكة و port forwarding](https://docs.oracle.com/en/virtualization/virtualbox/6.1/user/networkingdetails.html)
- [Ubuntu Server 24.04.5 ISO](https://releases.ubuntu.com/24.04/ubuntu-24.04.5-live-server-amd64.iso)
- [متطلبات Ubuntu Server 24.04](https://ubuntu.com/server/docs/reference/installation/system-requirements/)
- [خطوات التثبيت اليدوية](../manual.md) · [البداية](../README.md) · [النسخ الاحتياطي والاسترجاع](BACKUP-RESTORE.md)
