**الريبو:** <https://github.com/saifelsheikh300/erpnext>

# ويندوز ٧: تثبيت ERPNext في Ubuntu Server داخل VirtualBox

الدليل ده لجهاز Windows 7 ‏64-bit فيه 4 جيجا رام. هنشغّل ERPNext في Ubuntu Server من غير سطح مكتب، داخل جهاز افتراضي اسمه `ERPNext`، ونفتح شاشة النظام من متصفح ويندوز.

**قبل ما تبدأ:** Windows 7 وVirtualBox 6.1.50 وبرامج التصفح القديمة لم تعد مسارًا آمنًا ومدعومًا للاستخدام اليومي. VirtualBox 6.1.50 آخر إصدار 6.1 معروف إنه يشتغل على Windows 7، لكن Windows 7 مش نظام مضيف مدعوم رسميًا، وقد يفشل فحص الحماية (hardening). لو ظهرت رسالة hardening أو فشل تشغيل الجهاز، شوف قسم البدائل في آخر الدليل. لا تفتح منفذ النظام على الإنترنت.

## دليل الرموز

في الدليل ده كله، أي حاجة بين علامتين `< >` معناها إنك بتستبدلها بالحاجة بتاعتك. مش بتكتب الأقواس نفسها.

| الرمز | معناه | مثال |
| --- | --- | --- |
| `<اسم-اليوزر-في-ويندوز>` | اسم حساب ويندوز بتاعك — اللي بتلاقيه في `C:\Users` | `saif` أو `ibrahim` |
| `<اسم-اليوزر-في-أوبونتو>` | اللي كتبته في شاشة البروفايل جوه التثبيت | عند سيف: `saif` · عند إبراهيم: `ibrahim` |
| `<باسورد-أوبونتو>` | كلمة المرور اللي كتبتها في نفس الشاشة | — |

**ملاحظة:** الأوامر اللي فيها `$HOME` أو `$(id -u)` أو `~/` بتشتغل لوحدها مع أي اسم — **مش محتاجة أي تبديل**.

**قاعدة:** قبل أي أمر أو مسار فيه `<...>`، بدّل `<...>` بالحاجة بتاعتك الأول، وبعدها نفّذ.

## ٠. اختبر المحاكاة الافتراضية (VT-x) قبل أي حاجة

المحاكاة الافتراضية (VT-x للإنتل أو AMD-V لـAMD) لازم تكون مفعّلة، وإلا VirtualBox مش هيقدر يشغّل الجهاز أصلًا. **ده الإعداد الوحيد اللي محتاج BIOS.**

افتح **Start** واكتب `cmd`، وبعدين نفّذ:

```bat
wmic cpu get name,VirtualizationFirmwareEnabled
```

| النتيجة | معناها | تعمل إيه |
| --- | --- | --- |
| `TRUE` | المحاكاة مفعّلة | كمّل على طول، مفيش أي إعداد BIOS مطلوب |
| `FALSE` | المحاكاة مقفولة من الـBIOS | دخل BIOS وفعّل **Intel VT-x** أو **AMD-V** (اسمها ساعات `Virtualization Technology` أو `SVM Mode`) |
| الأمر بيرجع خطأ | `wmic` مش موجود | كمّل وجرّب تشغيل الـVM — لو المحاكاة مقفولة VirtualBox هيقولك بنفسه |

لو المحاكاة مقفولة، VirtualBox بيطلع رسالة زي دي لما تشغّل الجهاز:

```text
VT-x is disabled in the BIOS for all CPU modes (VERR_VMX_MSR_ALL_VMX_DISABLED)
```

أو:

```text
This kernel requires an x86-64 CPU, but only detected an i686 CPU.
```

الاتنين معناهم واحد: المحاكاة مقفولة. اقفل الجهاز، دخل BIOS (غالبًا **F2** أو **Del** أو **F10** وقت التشغيل)، فعّل الخيار، احفظ، وارجع.

## ١. المتطلبات

- Windows 7 بنسخة 64-bit، ومعالج يدعم Intel VT-x أو AMD-V، وتكون خاصية المحاكاة الافتراضية مفعّلة من BIOS/UEFI.
- 4 جيجا رام. هنخصص ٢٥٦٠ ميجا للـVM، والباقي لويندوز. اقفل البرامج والتبويبات غير الضرورية وقت التثبيت.
- **40 جيجا** مساحة فاضية على الأقل على قرص ويندوز، والقرص الافتراضي للـVM هيكون **40 جيجا**.
- إنترنت أثناء تنزيل الملفات والتثبيت الأول. التثبيت طويل، وقد يستغرق ساعات على جهاز 4 جيجا.
- حساب GitHub عنده صلاحية قراءة الريبو الخاص `saifelsheikh300/erpnext` لتنزيل ملف التثبيت.

Ubuntu Server 24.04 نفسه يقترح 3 جيجا رام أو أكثر، والقرص المقترح 25 جيجا أو أكثر. إعداد الـVM هنا أقل من توصية الذاكرة، لذلك توقّع بطئًا واحتمال توقف البناء إذا نفدت الذاكرة. [متطلبات Ubuntu Server الرسمية](https://ubuntu.com/server/docs/reference/installation/system-requirements/).

## ٢. نزّل VirtualBox 6.1.50

دوس على اللينك الأول يبدأ التحميل على طول، وبعد ما تثبته دوس على التاني لو عايز توصّل فلاشة USB بالجهاز الافتراضي.

1. [تنزيل VirtualBox 6.1.50 لويندوز — ملف التثبيت، حوالي 107 ميجا](https://download.virtualbox.org/virtualbox/6.1.50/VirtualBox-6.1.50-161033-Win.exe)
2. [تنزيل Extension Pack — اختياري، حوالي 11 ميجا، بيدي دعم USB 2.0/3.0 للجهاز الافتراضي](https://download.virtualbox.org/virtualbox/6.1.50/Oracle_VM_VirtualBox_Extension_Pack-6.1.50-161033.vbox-extpack)
### معالج تثبيت VirtualBox — شاشة بشاشة

1. **Welcome to the Oracle VM VirtualBox Setup Wizard** → **Next**.
2. **Custom Setup** → سيب كل حاجة زي ما هي (كل المكوّنات مختارة) → **Next**.
3. **Warning: Network Interfaces** → **Yes**. (ده اللي بيعمل كرت الشبكة الافتراضي؛ ممكن الإنترنت يفصل ثواني.)
4. **Missing Dependencies** (لو ظهرت: Python core / Visual C++) → **Yes** ويحمّلها لوحده.
5. **Ready to Install** → **Install**.
6. **Oracle VM VirtualBox … Installation is complete** → **Finish**. (لو سأل عن إعادة تشغيل ويندوز، اعملها قبل ما تكمل.)

### Extension Pack (اختياري)

افتح VirtualBox → **File → Preferences → Extensions** → اضغط **+** → اختار `Oracle_VM_VirtualBox_Extension_Pack-6.1.50-161033.vbox-extpack` → **Install** → اقبل الرخصة (اسكرول لآخرها) → **I Agree**.

> باقي الملفات (نسخ لينكس وماك، وملف `SHA256SUMS`) في [مجلد VirtualBox 6.1.50 الرسمي](https://download.virtualbox.org/virtualbox/6.1.50/).

> **ملاحظة على النسخة:** 6.1.50 هي آخر نسخة 6.1، وهي شغالة تمام على ويندوز ٧ 64-bit — لو نزّلتها واشتغلت معاك، ما تغيّرهاش. المشكلة المعروفة بالـBSOD على ويندوز ٧ 64-bit في **6.1.46** بالتحديد، فمتستخدمهاش. ولو احتجت نسخة أقدم، **6.1.44** هي آخر نسخة قبل 6.1.46. (النسخة **6.1.45 مش موجودة** في أرشيف أوراكل الرسمي أصلًا.) و**متستخدمش VirtualBox 7** — مش بيشتغل على ويندوز ٧ كـhost.

> النسخة قديمة ومش بتتلقى تحديثات أمان حديثة. ما تستخدمهاش لتشغيل أجهزة افتراضية من مصادر مجهولة.

## ٣. نزّل Ubuntu Server

افتح الرابط المباشر ده. المفروض يبدأ تنزيل الملف فورًا:

[تنزيل Ubuntu Server 24.04.5 لـ64-bit (حوالي 3.8 جيجا)](https://releases.ubuntu.com/24.04/ubuntu-24.04.5-live-server-amd64.iso)

ده **Ubuntu Server**، مش Ubuntu Desktop. ما تختارش ملفًا فيه كلمة `desktop`.

## ٤. نزّل ملف المثبّت من الريبو الخاص وانقله للـVM

**اضغط على اللينك ده وهو نازل على طول لأنك داخل بحسابك:**

https://github.com/saifelsheikh300/erpnext/releases/download/installer-latest/install-bench-ubuntu.sh

اللينك ده من صفحة **Releases** (تاج `installer-latest`)، فالمتصفح بينزّل الملف على طول من غير ما يفتحه كنص.

الملف اسمه `install-bench-ubuntu.sh`، وحجمه حوالي 552 كيلوبايت، وبصمة `sha256` بتاعته:

```text
25cdd83c193b0f6b6613a07a1821293a8428224be6ef1dfa644a7cc8e5c70167
```

**خطة بديلة** لو اللينك مش شغال عندك: افتح [صفحة الـRelease](https://github.com/saifelsheikh300/erpnext/releases/tag/installer-latest) ونزّل الملف من قسم **Assets**، أو نزّله من صفحة الريبو. ولو المتصفح فتح الملف كنص بدل ما ينزّله، اضغط **Ctrl+S** واحفظه بنفس الاسم.

الملف بينزل افتراضيًا في:

```text
C:\Users\<اسم-اليوزر-في-ويندوز>\Downloads
```

بعد ما ينزل، اعمل مجلد اسمه:

```text
C:\Users\<اسم-اليوزر-في-ويندوز>\ERPNext-Transfer
```

وانقل الملف جواه (أو انسخه على فلاشة USB).

**بدّل `<اسم-اليوزر-في-ويندوز>` باسم حساب ويندوز بتاعك.**

1. في VirtualBox، بعد إنشاء الجهاز الافتراضي وقبل تثبيت Ubuntu أو بعد إطفائه، افتح **Settings → Shared Folders**، وأضف المجلد ده:

```text
C:\Users\<اسم-اليوزر-في-ويندوز>\ERPNext-Transfer
```

باسم `erpnext-share`. اختار **Auto-mount** و**Make Permanent**.

**بدّل `<اسم-اليوزر-في-ويندوز>` باسم حساب ويندوز بتاعك.**
2. بعد بدء Ubuntu، ثبّت أدوات المجلد المشترك. لو ظهرت رسالة إن VirtualBox Guest Additions مش متوافقة، استخدم ISO Guest Additions المطابق لنسخة المضيف 6.1.50 من [مجلد Oracle الرسمي](https://download.virtualbox.org/virtualbox/6.1.50/) بدل تثبيت إصدار مختلف.

## ٥. أنشئ الجهاز الافتراضي واضبط الشبكة

المعالج بيقوم بـ**٦ شاشات** ورا بعض. تحت كل شاشة: اسمها زي ما هو مكتوب فوق في VirtualBox، واللي تختاره، ورقمه في القايمة، وليه.

> **قاعدة الترتيب:** لما أقول «الأول/التاني/التالت» أقصد ترتيب الاختيار في القايمة من فوق لتحت. لو عندك شاشة فيها قايمة جانبية (زي نوع النظام)، الترتيب هو اللي بتشوفه أول ما تفتحها.

### الشاشة ١ — Name and operating system

| الخانة | اللي تحطه |
| --- | --- |
| **Name** | `ERPNext` |
| **Machine Folder** | سيبها زي ما هي (الافتراضي) |
| **Type** | **Linux** — في قايمة النوع (Windows, Solaris, BSD, **Linux**, Other) |
| **Version** | **Ubuntu (64-bit)** — في قايمة الإصدار |

**ليه:** الاسم هو اللي بيستخدمه أمر التشغيل التلقائي بعدين (`startvm "ERPNext"`)، فلازم يبقى بالحرف ده. والنوع/الإصدار هو اللي بيخلي VirtualBox يظبط إعدادات Ubuntu الافتراضية.

### الشاشة ٢ — Memory size

- حرّك السلايدر أو اكتب في الخانة: **2560 MB**.
- **تحذير:** لو الجهاز اللي بتشتغل عليه فيه 8 جيجا رام، **لسه حط 2560** — إحنا بنحاكي جهاز إبراهيم اللي فيه 4 جيجا، وعايزين نتأكد إن النظام شغال على نفس الظروف. لو حطيت أكتر، ممكن يشتغل عندك ويقع عنده.

### الشاشة ٣ — Hard disk

اختار **Create a virtual hard disk now** (الأول).

- التاني: `Do not add a virtual hard disk` — مش عايزينه.
- التالت: `Use an existing virtual hard disk file` — مش عايزينه، إحنا بنعمل قرص جديد.

### الشاشة ٤ — Hard disk file type

اختار **VDI (VirtualBox Disk Image)** (الأول).

- التاني: `VHD (Virtual Hard Disk)` — لصيغة Hyper-V.
- التالت: `VMDK (Virtual Machine Disk)` — لصيغة VMware.

**ليه:** VDI هو الصيغة الأصلية لـVirtualBox، وأسرع وأبسط في النسخ والاحتياط.

### الشاشة ٥ — Storage on physical hard disk

اختار **Dynamically allocated** (الأول).

- التاني: `Fixed size` — بيحجز 40 جيجا مرة واحدة من أول يوم.

**ليه:** الديناميكي بيبدأ صغير ويكبر مع الاستخدام لحد 40 جيجا، فمش بياخد مساحة على قرص ويندوز من غير داعي.

### الشاشة ٦ — File location and size

- **File location:** سيبها زي ما هي.
- **Size:** **40.00 GB**.

اضغط **Create**. كده الجهاز اتعمل، ولسه محتاج ٣ إعدادات.

### بعد الإنشاء — Settings

1. **Settings → System → Processor:** خلي **Processor(s) = 2**. (سيب **Motherboard** زي ما هي: 2560 ميجا.)
2. **Settings → Network → Adapter 1:**
   - علّم **Enable Network Adapter**.
   - **Attached to: NAT**.
3. وفي نفس الشاشة: **Advanced → Port Forwarding** → اضغط أيقونة **+** (الإضافة) وحط:

   | الخانة | القيمة |
   | --- | --- |
   | Name | `ERPNext` |
   | Protocol | `TCP` |
   | Host IP | `127.0.0.1` |
   | Host Port | `8000` |
   | Guest IP | سيبها فاضية |
   | Guest Port | `8000` |

   القاعدة دي بتخلي كروم على ويندوز يفتح `http://localhost:8000`، من غير ما نعرّض النظام للشبكة أو الإنترنت.

### Settings → Storage: ركّب ملف أوبونتو

1. من الشاشة الرئيسية للجهاز: **Settings → Storage**.
2. تحت **Controller: IDE** هتلاقي **Empty** جنبها أيقونة قرص — اختارها.
3. على اليمين: أيقونة القرص الصغيرة → **Choose a disk file...**.
4. اختار `ubuntu-24.04.5-live-server-amd64.iso` اللي نزّلته، وبعدها **OK**.

### أول تشغيل

اضغط **Start** (السهم الأخضر). أول مرة ممكن تطلع رسالة تحذير عن الكيبورد أو الـauto-capture — اضغط **Capture** أو **OK**، ولو المؤشر اتقفل جوه النافذة اضغط **Host key** (افتراضيًا **Right Ctrl**) عشان تخرج منه.

بعد كده بتدخل على شاشة تثبيت أوبونتو — القسم اللي بعده.

## ٦. ثبّت Ubuntu Server 24.04

كل شاشة هنا بالترتيب اللي هتشوفها. الاختيار اللي بينفعك مكتوب، ورقمه في القايمة، وليه.

### الشاشة ١ — GRUB (شاشة سوداء أول ما يشتغل)

اختار **Try or Install Ubuntu Server** (الأول) واضغط **Enter**.

### الشاشة ٢ — Language

اختار **English** (الاختيار الأول في القايمة).

**ليه:** أسماء القوائم والأخطاء اللي في الدليل ده كلها إنجليزي، فتختارها بسهولة. ده مش لغة النظام بعد التثبيت.

### الشاشة ٣ — Keyboard configuration

- **Layout:** **English (US)** (الأول).
- **Variant:** سيبها فاضية.
- اضغط **Done**. لو ظهرت شاشة اختبار الكيبورد، اضغط **Continue**.

### الشاشة ٤ — Type of install

اختار **Ubuntu Server** (الأول) — **مش** `Ubuntu Server (minimized)` (التاني).

**ليه:** نسخة minimized بتشيل حزم أساسية (منها حاجات Python محتاجها bench)، فتوقع مشاكل أثناء التثبيت.

### الشاشة ٥ — Network configuration

- هتلاقي `eth0` أو `enp0s3` عليها **DHCP** ومكتوب جنبها IP — سيبها زي ما هي.
- اضغط **Done**.
- لو ظهرت شاشة **Confirm network configuration**، اضغط **Continue**.

**ليه:** الـNAT في VirtualBox بيوزّع IP تلقائي، والإنترنت لازم للتثبيت.

### الشاشة ٦ — Configure proxy

سيب الخانة **فاضية** واضغط **Done**.

### الشاشة ٧ — Ubuntu archive mirror

سيب العنوان الافتراضي زي ما هو واضغط **Done**.
لو ظهرت شاشة **Configure Ubuntu archive mirror** تانية بتأكيد العنوان، اضغط **Continue**.

### الشاشة ٨ — Storage configuration

اختار **Use an entire disk** (الأول) — مش `Custom storage layout` (التاني).

- في الشاشة اللي بعدها: **القرص** لازم يبان `VBOX HARDDISK` أو `ATA VBOX` بحجم **40 جيجا** تقريبًا. ده قرص الـVM.
- **مفيش أي قرص ويندوز حقيقي جوه الـVM** — اللي بتشوفه هو القرص الافتراضي بس.
- سيب **Set up this disk as an LVM group** زي ما هو (معلّم)، و**Encrypt** مش معلّم.
- اضغط **Done** → شاشة **Confirm destructive action** → اختار **Continue**.

**ليه:** التقسيم الافتراضي بيعمل كل اللي إحنا محتاجينه. أي تعديل يدوي هنا مش هيفيد.

### الشاشة ٩ — Profile setup

| الخانة | اللي تحطه |
| --- | --- |
| **Your name** | اسمك |
| **Your server's name** | `erpnext` |
| **Pick a username** | `<اسم-اليوزر-في-أوبونتو>` — عند سيف `saif`، عند إبراهيم `ibrahim` |
| **Choose a password** | `<باسورد-أوبونتو>` — كلمة مرور قوية |
| **Confirm your password** | نفس الكلمة |

كلمة المرور مش بتظهر أثناء الكتابة — ده طبيعي، اكتبها وكمّل. سجّلها في مكان آمن، هتحتاجها مع كل `sudo`.

> **مهم:** اللي كتبته في `Pick a username` هو `<اسم-اليوزر-في-أوبونتو>` بتاعك. سجّله، لأنه هو اللي هتستخدمه في شاشة الدخول. الأوامر نفسها بتشتغل مع أي اسم لأنها بتستخدم `$HOME` و`$(id -u)` — **مفيش أي أمر محتاج تكتب فيه اسم اليوزر**.

### الشاشة ١٠ — SSH Setup

- **علّم على `Install OpenSSH server`** — بالمسافة (Space) على الخانة.
- سيب `Import SSH identity` على **No**.
- اضغط **Done**.

**ليه:** بتخليك تدخل على الـVM من ويندوز لو شاشة VirtualBox اتقفلت أو الكيبورد باظ، وتنسخ وتلصق الأوامر بدل ما تكتبها بالإيد.

### الشاشة ١١ — Featured Server Snaps

**متختارش أي حزمة** — سيب كل الخيارات فاضية واضغط **Done**.

**ليه:** كل اللي محتاجه المثبت بيتثبت من apt، والـsnaps بتزوّد وقت ومساحة على الفاضي.

### الشاشة ١٢ — Installing system

سيبه يشتغل. لما يخلص ويقول **Reboot Now**، اضغط **Enter**.

قبل ما يعيد التشغيل ممكن يطلب إزالة وسيط التثبيت: من قائمة نافذة الـVM اختار **Devices → Optical Drives → Remove disk from virtual drive**، وبعدها **Enter**.

### الشاشة ١٣ — أول دخول

هتلاقي `erpnext login:` — اكتب `<اسم-اليوزر-في-أوبونتو>`، وبعدها `<باسورد-أوبونتو>`.

## ٧. أول أوامر بعد إعادة تشغيل Ubuntu

أول أمر تكتبه بعد تسجيل الدخول هو تحديث قائمة الحزم:

```bash
sudo apt update
```

لو سأل عن كلمة المرور، اكتب `<باسورد-أوبونتو>` واضغط Enter. مش هتشوف الحروف أثناء الكتابة.

بعدها ثبّت أدوات المجلد المشترك:

```bash
sudo apt install -y virtualbox-guest-utils
```

اربط مجلد ويندوز داخل Ubuntu (أمر قصير، بيتكتب في الكونسول من غير تعب):

```bash
sudo mount -t vboxsf erpnext-share /mnt
```

انسخ ملف المثبّت إلى مجلد المستخدم:

```bash
cp /mnt/install-bench-ubuntu.sh ~/install-bench-ubuntu.sh
```

**بديل** لو الأمر القصير ما نفعش أو محتاج مسار وصلاحيات مختلفة: اعمل نقطة تركيب باسم `/mnt/hostshare` واضبط مالك الملفات على مستخدمك:

```bash
sudo mkdir -p /mnt/hostshare
sudo mount -t vboxsf -o uid=$(id -u),gid=$(id -g) erpnext-share /mnt/hostshare
```

وساعتها انسخ من المسار التاني:

```bash
cp /mnt/hostshare/install-bench-ubuntu.sh ~/install-bench-ubuntu.sh
```

اتأكد إن الملف موجود واسمه صحيح:

```bash
ls -lh ~/install-bench-ubuntu.sh
```

لو ظهر خطأ `vboxsf` غير معروف، فـGuest Additions مش متثبتة أو مش شغالة. من نافذة VirtualBox اختار **Devices → Insert Guest Additions CD Image**، ثم راجع خطوات Guest Additions في [دليل VirtualBox الرسمي](https://www.virtualbox.org/manual/ch04.html)، واستخدم ISO المطابق لنسخة المضيف 6.1.50. ارجع وجرب أمر الربط تاني بعد تثبيت الإضافات وإعادة تشغيل Ubuntu.

## ٧-ب. الـswap (المثبّت بيعمله لوحده)

الـVM مخصص له 2.5 جيجا رام بس، وبناء الواجهة ممكن يقع من غير swap. **مش محتاج تكتب حاجة**: أول ما تشغّل المثبّت، بيفحص الجهاز، ولو الرام أقل من 4 جيجا ومفيش swap شغال، بيعمل `/swapfile` بحجم 4 جيجا ويضيفه في `/etc/fstab` بنفسه. وبيطبع لك واحد من السطرين:

```text
اتعمل swap 4 جيجا
swap موجود بالفعل
```

بعد التثبيت تقدر تتأكد:

```bash
free -h
swapon --show
```

المفروض تشوف 4 جيجا swap في الاتنين. لو `free` مش عارفها، ثبّت الحزمة: `sudo apt install -y procps`.

**ولو حبيت تعملها بإيدك** (مش مطلوب): `sudo fallocate -l 4G /swapfile` ثم `sudo chmod 600 /swapfile` ثم `sudo mkswap /swapfile` ثم `sudo swapon /swapfile`، وبعدها `echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab`.

## ٧-ج. الوصول من ويندوز بـSSH (عشان تلصق الأوامر)

**ليه:** كونسول أوبونتو جوه نافذة VirtualBox **مفيهوش لصق**، و**Shared Clipboard مش بيشتغل** من غير واجهة رسومية — وإحنا مثبتين Ubuntu Server من غير واجهة. فبتفتح SSH من ويندوز وتلصق عادي.

**وخد بالك من حاجتين قبل ما تبدأ:**

- **أوبونتو Server مفيهاش ماوس ولا واجهة رسومية.** الشاشة كلها نص أسود بتكتب فيه بالأوامر، وده طبيعي ومش عطل.
- **الجهاز لازم يفضل شغال في VirtualBox** طول ما إنت بتشتغل عليه. متقفلوش من علامة **X** — ده بيساويه زي ما تكون فصلت الكهرباء، وممكن يبوّظ الملفات. ولما تيجي تقفل، اكتب الأمر ده من PuTTY: `sudo poweroff`.

### ١) افتح بورت SSH في VirtualBox

1. والجهاز الافتراضي **مقفول** (أو من قائمة **Devices** وهو شغال): **Devices → Network → Network Settings**.
2. **Advanced → Port Forwarding**.
3. اضغط **+** وضيف السطر ده:

   | الخانة | القيمة |
   | --- | --- |
   | Name | `ssh` |
   | Protocol | `TCP` |
   | Host IP | `127.0.0.1` |
   | Host Port | `2222` |
   | Guest IP | سيبها فاضية |
   | Guest Port | `22` |

4. **OK**.

### ٢) شغّل خدمة SSH جوه أوبونتو

اكتب الأوامر دي في كونسول VirtualBox (آخر مرة هتكتب بإيدك):

```bash
sudo apt install -y openssh-server
sudo systemctl daemon-reload
sudo systemctl enable --now ssh
```

**خطوة `daemon-reload` مش زيادة.** من غيرها `sudo systemctl enable --now ssh` بيرجع الخطأ `Unit file ssh.service does not exist` ويفضل واقف عندها. لو شفت الخطأ ده، نفّذ `sudo systemctl daemon-reload` وبعدها `sudo systemctl enable --now ssh` تاني.

اتأكد إن الخدمة شغالة:

```bash
systemctl is-active ssh
```

المفروض يطبع `active`.

### ٣) نزّل PuTTY على ويندوز

اللينك المباشر ده بينزّل الملف على طول (مش محتاج تثبيت، بيشتغل بالضغط عليه):

https://the.earth.li/~sgtatham/putty/latest/w64/putty.exe

ولو اللينك المباشر مش شغال عندك: صفحة الموقع الرسمي https://www.putty.org/ وفيها لينك نسخة 64-bit.

### ٤) اتصل

1. افتح PuTTY.
2. **Host Name:** `127.0.0.1`
3. **Port:** `2222`
4. **Connection type:** `SSH`
5. **Open**.
6. أول مرة هيظهر سؤال عن مفتاح الجهاز (host key) → **Accept**.
7. **login as:** اكتب `<اسم-اليوزر-في-أوبونتو>` (عند سيف `saif`، عند إبراهيم `ibrahim`).
8. **Password:** اكتب `<باسورد-أوبونتو>` (مش هيظهر أثناء الكتابة، ده طبيعي).

**بدّل `<اسم-اليوزر-في-أوبونتو>` و`<باسورد-أوبونتو>` بحاجاتك.**

### ٥) اللصق في PuTTY

**اللصق:** كليك **يمين** بالماوس في نافذة PuTTY → الأمر بيتلصق وينفّذ فورًا (لو فيه سطر واحد).
**النسخ:** علّم على النص بالماوس، وبيروح للـclipboard لوحده.

من هنا ورايح: كل الأوامر في الدليل ده تنسخها من المتصفح وتلصقها في PuTTY.

**ولما تخلص شغل أو تعيد تشغيل الجهاز:** اقفل من الأمر `sudo poweroff` (أو `sudo reboot` لإعادة التشغيل) مش من علامة **X** بتاعة نافذة VirtualBox.

### ملاحظة أمنية

سيب **Host IP = `127.0.0.1`** مش فاضية. لو سيبتها فاضية، البورت 2222 هيتفتح على الشبكة كلها وأي حد على نفس الواي فاي يقدر يحاول يدخل على الـVM. بـ`127.0.0.1` البورت متاح لجهازك بس.

## ٨. شغّل المثبّت

اتأكد إن الإنترنت شغال. شغّل المثبّت من حسابك العادي `<اسم-اليوزر-في-أوبونتو>` (اللي عملته في الشاشة ٩)، **مش** من جلسة root:

```bash
bash ~/install-bench-ubuntu.sh
```

**مش محتاج تعمل swap بإيدك قبل التشغيل.** المثبّت الجديد بيعملها لوحده أول ما يشتغل: بيطبع «اتعمل swap 4 جيجا» أو «swap موجود بالفعل» (التفاصيل في القسم ٧-ب).

وافق على كلمة مرور Ubuntu لما يطلب `sudo`، وسيبه يكمل. ما تقفلش نافذة الطرفية وما تطفّيش الجهاز أثناء التنزيل أو التثبيت. المثبّت ممكن ياخد وقتًا طويلًا، وخصوصًا بناء الواجهة على جهاز 4 جيجا.

في نهاية التشغيل، دور على `DONE` ورسالة نجاح أو تقرير `doctor.sh`. المثبّت يحفظ بيانات الدخول في:

```text
~/erpnext-passwords.txt
```

بيانات ERPNext هي اسم المستخدم `Administrator` وكلمة المرور التي يطبعها المثبّت. الملف يحتوي أيضًا على كلمات مرور أخرى لخدمات النظام؛ ما تبعتهوش لحد وما ترفعهش للريبو.

## ٩. أول دخول للنظام

1. بعد اكتمال التثبيت وحفظ بيانات الدخول، أعد تشغيل Ubuntu:

```bash
sudo reboot
```

2. بعد رجوع Ubuntu، استنى **3 دقائق** عشان الخدمات تلحق تبدأ.
3. على ويندوز افتح **Chrome** واكتب في شريط العنوان:

```text
http://localhost:8000
```

4. هتفتح شاشة دخول ERPNext فيها خانتين بس:
   - **Email:** اكتب `Administrator`
   - **Password:** كلمة مرور الأدمن اللي طبعها المثبّت في آخر التثبيت (سطر `ADMINPASS`)

   لو الملف مش قدامك، افتحه من Ubuntu بـ`cat ~/erpnext-passwords.txt`.
5. بعد الدخول هتظهر شاشة إعداد أول مرة (الشركة، العملة، الدولة) — كمّلها أو اتخطاها، النظام شغال قبلها وبعدها.

> لو الصفحة مش بتفتح: راجع القسم ١٢ (الأعطال) — أول حاجة: هل الـVM شغال؟ وتاني حاجة: قاعدة port forwarding 8000 موجودة؟

> تنبيه أمان: Google أعلنت أن Chrome 109 هو آخر إصدار يدعم Windows 7، ولن تصله تحديثات جديدة. Mozilla تقول إن Firefox ESR 115 هو آخر فرع يدعم Windows 7، وإن تحديثاته الأمنية ممتدة حاليًا حتى مارس 2027. استخدم نظامًا أحدث للإنترنت والحسابات الحساسة متى أمكن. [إعلان Chrome](https://support.google.com/chrome/thread/185534985/sunsetting-support-for-windows-7-8-8-1-and-windows-server-2012-and-2012-r2-in-early-2023?hl=en) · [دعم Firefox على Windows 7](https://support.mozilla.org/en-US/kb/firefox-users-windows-7-8-and-81-moving-extended-support).

## ١٠. تشغيل الجهاز تلقائيًا عند دخول ويندوز

بعد ما تتأكد إن Ubuntu وERPNext اشتغلوا، اعمل اختصارًا في مجلد بدء التشغيل:

1. في ويندوز اضغط **Win+R** واكتب `shell:startup` ثم Enter.
2. في المجلد اللي يفتح، اضغط بزر الفأرة اليمين واختر **New → Shortcut**.
3. في **Type the location of the item** الصق السطر التالي بالضبط:

```text
"C:\Program Files\Oracle\VirtualBox\VBoxManage.exe" startvm "ERPNext" --type headless
```

4. سمّ الاختصار `ERPNext Server`، ثم **Finish**.

شاشات الاختصار بالترتيب: **Create Shortcut** (الصق المسار) → **Next** → **Select a Title for the Program** (اكتب `ERPNext Server`) → **Finish**.

بعد تسجيل الدخول إلى ويندوز، سيبدأ الجهاز الافتراضي في الخلفية. انتظر **3 دقائق** قبل فتح المتصفح. إذا لم يوجد الملف في المسار أعلاه، ابحث عن `VBoxManage.exe` في مجلد تثبيت VirtualBox وعدّل مسار الملف الأول فقط.

## ١١. الأداء على جهاز 4 جيجا

الـVM مخصص له 2.5 جيجا فقط، وده أقل من الذاكرة المقترحة لـUbuntu Server. السكريبت يحذّر لما الرام قليلة، ويضبط ذاكرة قاعدة البيانات تلقائيًا حسب الرام المتاحة. ده لا يضمن سرعة عالية: بناء الواجهة والتقارير قد يكونوا بطيئين، وممكن Windows نفسه يبقى بطيئًا لأن المتاح له حوالي 1.5 جيجا.

- اقفل البرامج والتبويبات غير الضرورية في ويندوز قبل تشغيل التثبيت أو بناء الواجهة.
- خليك على 2560 MB للـVM، ولا تزودها على حساب ويندوز.
- خلي مساحة القرص كافية. قرص الـVM ديناميكي لكنه ممكن يكبر لحد 40 جيجا.
- لو فشل البناء بسبب نفاد الذاكرة، اترك الخطأ ظاهرًا، اقفل البرامج الأخرى، ثم شغّل المثبّت مرة أخرى؛ هو مصمم يكمل من المرحلة التي توقّف فيها.

## ١١-ب. لو الرام ضاقت أو البناء وقع (OOM)

علامات المشكلة: `Killed` وسط `bench build`، أو `Cannot allocate memory`، أو الجهاز بقى بطيء جدًا، أو الـVM قفل فجأة.

اتعامل بالترتيب ده:

1. **اتأكد إن الـswap شغال.** `free -h` و`swapon --show`. لو مفيش swap، نفّذ خطوات القسم ٧-ب.
2. **اقفل أي حاجة شغالة على ويندوز**: المتصفحات، واتساب، أي برنامج مش محتاجه. سيب للـVM أكبر رام ممكنة.
3. **شغّل المثبّت تاني**: `bash ~/install-bench-ubuntu.sh` — مصمم يكمّل من المحطة اللي وقف عندها، مش من الأول.
4. **لو وقع في `bench build` بالتحديد**، جرّبه لوحده بعد ما تقفل كل حاجة:

   ```bash
   cd ~/frappe/frappe-bench && bench build
   ```

5. **زوّد الرام مؤقتًا** بس لو ويندوز عنده مساحة: اقفل الـVM، **Settings → System**، خلّي الذاكرة 3072 ميجا، شغّله، وكمّل. بعد ما تخلص رجّعها 2560.
6. **آخر حل:** ثبّت على جهاز تاني (ويندوز 10 أو لينكس) واستخدم كروم على ويندوز ٧ كشاشة بس، وافتح `http://<ip-الجهاز-التاني>:8000`.

**متزوّدش الرام فوق 2560 على جهاز 4 جيجا من غير ما تقفل ويندوز نفسه** — ويندوز هيعمل swap على القرص والجهاز هيبقى أبطأ من الأول.

## ١٢. فحص الأعطال باستخدام doctor.sh

بعد التثبيت، ملف الفحص موجود هنا:

```text
~/src/erpnext-main/customizations/doctor.sh
```

لتشغيل الفحص والإصلاح التلقائي:

```bash
bash ~/src/erpnext-main/customizations/doctor.sh \\
  --site site1.local \\
  --bench ~/frappe/frappe-bench \\
  --port 8000
```

للفحص فقط من غير إصلاحات:

```bash
bash ~/src/erpnext-main/customizations/doctor.sh --no-repair
```

قد ينتظر الفحص حتى 5 دقائق بعد إعادة التشغيل قبل ما يعتبر خدمة متأخرة فاشلة. اقرأ الرسائل التي يطبعها، واحتفظ بها عند طلب المساعدة. لا تشغّل أوامر حذف قواعد البيانات كحل لمشكلة بدء التشغيل.

## ١٣. لو VirtualBox ما اشتغلش

- آخر إصدار 6.1 معروف إنه يعمل على Windows 7 هو **VirtualBox 6.1.50**، لكن Windows 7 ليس مضيفًا مدعومًا رسميًا، وقد يتوقف البرنامج عند فحص hardening. جرّب تحديث تعريفات ويندوز المتاحة، وتأكد إن برنامج الحماية لم يحذف ملفات VirtualBox. لا تعطّل الحماية عشوائيًا.
- البديل هو **VMware Workstation Player 15.5**؛ رد دعم VMware يذكر أن Player 15.5 يتبع متطلبات Workstation Pro 15.5 وأن Windows 7 وما بعده مدعوم كمضيف. النسخة قديمة، فلا تتوقع دعمًا أو تحديثات أمان حالية. [رد VMware عن توافق 15.5](https://community.broadcom.com/vmware-cloud-foundation/communities/community-home/digestviewer/viewthread?CommunityKey=fb707ac3-9412-4fad-b7af-018f5da56d9f&GroupId=7171&MessageKey=41dde543-6776-46e9-be62-6d2de02629eb).
- لو فشل الخياران، ثبّت Ubuntu Server والـERPNext على جهاز Windows 10 أو Linux، أو على جهاز آخر في المحل. مش لازم جهاز المتصفح يكون هو نفس جهاز الخادم. من جهاز المتصفح اتصل بعنوان الخادم داخل الشبكة المحلية؛ لا تستخدم `localhost` إلا لو المتصفح والخادم على نفس الكمبيوتر، ولا تفتح منفذ 8000 على الإنترنت.

## ١٤. الإنترنت والاستخدام من غير إنترنت

- يلزم الإنترنت أثناء التثبيت لتنزيل Ubuntu والحزم ومكونات ERPNext.
- بعد اكتمال التثبيت، يقدر المتصفح على نفس الكمبيوتر يفتح ERPNext محليًا من `http://localhost:8000` حتى لو الإنترنت فصل، بشرط أن ويندوز والـVM شغالان.
- الوصول من موبايل أو كمبيوتر آخر يعتمد على اتصال الشبكة المحلية وإعدادها، أما الوصول من خارج المكان فيحتاج إنترنت وإعداد وصول آمن منفصل. لا تفتح منفذ ERPNext مباشرة للإنترنت.
- ميزات النسخ أو الخدمات التي تعتمد على الإنترنت، مثل Dropbox، لا تعمل أثناء انقطاعه. بيانات ERPNext المحلية تظل على قرص الـVM.

## روابط مرجعية

- [VirtualBox 6.1.50 downloads](https://download.virtualbox.org/virtualbox/6.1.50/)
- [VirtualBox 6.1: أنظمة المضيف وخطوات التثبيت](https://docs.oracle.com/en/virtualization/virtualbox/6.1/user/installation.html)
- [VirtualBox 6.1: إعدادات الشبكة وتحويل المنافذ](https://docs.oracle.com/en/virtualization/virtualbox/6.1/user/networkingdetails.html)
- [VirtualBox 6.1: أمر بدء الجهاز headless](https://docs.oracle.com/en/virtualization/virtualbox/6.1/user/vboxmanage.html)
- [Ubuntu Server 24.04.5 ISO](https://releases.ubuntu.com/24.04/ubuntu-24.04.5-live-server-amd64.iso)
- [متطلبات Ubuntu Server 24.04](https://ubuntu.com/server/docs/reference/installation/system-requirements/)
- [Frappe Framework: التثبيت والمتطلبات](https://docs.frappe.io/framework/user/en/installation)

<!-- Commit message: Add complete Windows 7 VirtualBox and Ubuntu Server ERPNext setup guide -->
