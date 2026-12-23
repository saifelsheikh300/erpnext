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

الملف اسمه `install-bench-ubuntu.sh`، وحجمه حوالي 570 كيلوبايت، وبصمة `sha256` بتاعته:

```text
7d13626198c8c34b3bd8c3cfaa4d3b63561ad5fdad034baaf41ca7bcdb4071d9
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

بعد كده في VirtualBox (بعد إنشاء الجهاز وقبل تثبيت Ubuntu أو بعد إطفائه): **Settings → Shared Folders**، وأضف نفس المجلد:

```text
C:\Users\<اسم-اليوزر-في-ويندوز>\ERPNext-Transfer
```

باسم `erpnext-share`، واختار **Auto-mount** و**Make Permanent**.

لو ظهرت رسالة إن VirtualBox Guest Additions مش متوافقة، استخدم ISO المطابق لنسخة المضيف 6.1.50 من [مجلد Oracle الرسمي](https://download.virtualbox.org/virtualbox/6.1.50/).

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

## ٧. الاتصال بالجهاز من ويندوز (اعمله الأول عشان تقدر تلصق)

**اعمل القسم ده الأول، لأنه هو اللي بيخليك تقدر تلصق الأوامر بدل ما تكتبها بإيدك.**

**وخد بالك من حاجتين قبل ما تبدأ:**

- **أوبونتو Server مفيهاش ماوس ولا واجهة رسومية.** الشاشة كلها نص أسود بتكتب فيه بالأوامر، وده طبيعي ومش عطل.
- **الجهاز لازم يفضل شغال في VirtualBox** طول ما إنت بتشتغل عليه. متقفلوش من علامة **X** — ده بيساويه زي ما تكون فصلت الكهرباء، وممكن يبوّظ الملفات. ولما تيجي تقفل، اكتب من PuTTY: `sudo poweroff`.

### ٧-١. إعداد Port Forwarding

عشان تقدر تدخل على الـVM من ويندوز، لازم تفتح بورت SSH:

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

**ملاحظة أمنية:** سيب **Host IP = `127.0.0.1`** مش فاضية. لو سيبتها فاضية، البورت 2222 هيتفتح على الشبكة كلها وأي حد على نفس الواي فاي يقدر يحاول يدخل على الـVM. بـ`127.0.0.1` البورت متاح لجهازك بس.

### ٧-٢. تثبيت خدمة SSH

اكتب الأوامر دي في كونسول VirtualBox (دي آخر أوامر هتكتبها بإيدك):

```bash
sudo apt update
sudo apt install -y openssh-server virtualbox-guest-utils
sudo systemctl daemon-reload
sudo systemctl enable --now ssh
```

`virtualbox-guest-utils` لازم في السطر ده، لأنه هو اللي بيخلي أمر الربط (`vboxsf`) في ٧-٤ يشتغل.

**خطوة `daemon-reload` مش زيادة.** من غيرها `sudo systemctl enable --now ssh` بيرجع الخطأ `Unit file ssh.service does not exist` ويفضل واقف عندها. لو شفت الخطأ ده، نفّذ `sudo systemctl daemon-reload` وبعدها `sudo systemctl enable --now ssh` تاني.

اتأكد إن الخدمة شغالة:

```bash
systemctl is-active ssh
```

المفروض يطبع `active`.

### ٧-٣. PuTTY والاتصال

**أ) نزّل PuTTY على ويندوز.** اللينك المباشر ده بينزّل الملف على طول (مش محتاج تثبيت، بيشتغل بالضغط عليه):

https://the.earth.li/~sgtatham/putty/latest/w64/putty.exe

**توافق PuTTY مع ويندوز ٧:** PuTTY بيدعم ويندوز من XP لحد 11، فنسخة ويندوز 7 مدعومة رسميًا ومش هتلاقي مشكلة.

**لو نسخة 64-bit عملت أي مشكلة** (نادر، بس ممكن على ويندوز ٧)، البديل نسخة 32-bit وبتشتغل على أي ويندوز:

https://the.earth.li/~sgtatham/putty/latest/w32/putty.exe

ولو اللينكين مش شغالين عندك: صفحة الموقع الرسمي https://www.putty.org/ وفيها النسختين.

**ب) اتصل:**

1. افتح PuTTY.
2. **Host Name:** `127.0.0.1`
3. **Port:** `2222`
4. **Connection type:** `SSH`
5. **Open**.
6. أول مرة هيظهر سؤال عن مفتاح الجهاز (host key) → **Accept**.
7. **login as:** اكتب `<اسم-اليوزر-في-أوبونتو>` (عند سيف `saif`، عند إبراهيم `ibrahim`).
8. **Password:** اكتب `<باسورد-أوبونتو>` (مش هيظهر أثناء الكتابة، ده طبيعي).

**بدّل `<اسم-اليوزر-في-أوبونتو>` و`<باسورد-أوبونتو>` بحاجاتك.**

**ج) اللصق في PuTTY:**

**اللصق:** كليك **يمين** بالماوس في نافذة PuTTY → الأمر بيتلصق وينفّذ فورًا (لو فيه سطر واحد).
**النسخ:** علّم على النص بالماوس، وبيروح للـclipboard لوحده.

من هنا ورايح: كل الأوامر في الدليل ده تنسخها من المتصفح وتلصقها في PuTTY.

**ولما تخلص شغل أو تعيد تشغيل الجهاز:** اقفل من الأمر `sudo poweroff` (أو `sudo reboot` لإعادة التشغيل) مش من علامة **X** بتاعة نافذة VirtualBox.

### ٧-٤. أول أمر بعد ما تدخل من PuTTY

**أ) اتأكد إن المثبّت في مكانه.** الملف لازم يكون في المجلد ده على ويندوز (نزّله من اللينك اللي في القسم ٤، واستبدل أي نسخة قديمة بنفس الاسم):

```text
C:\Users\<اسم-اليوزر-في-ويندوز>\ERPNext-Transfer
```

**بدّل `<اسم-اليوزر-في-ويندوز>` باسم اليوزر بتاعك في ويندوز.**

**ب) الأمر الوحيد اللي تكتبه في PuTTY:**

```bash
sudo mount -t vboxsf erpnext-share /mnt && bash /mnt/install-bench-ubuntu.sh
```

السطر ده بيربط مجلد `ERPNext-Transfer` جوه أوبونتو، وبعدها يشغّل المثبّت على طول. مش محتاج تنسخ الملف ولا تكتب أمر تاني.

## ٧-ب. سوّاب 4 جيجا swap (المثبّت بيعمله لوحده)

المثبّت بيعمل swap 4 جيجا لوحده لو الرام أقل من 4 جيجا، ومش محتاج تعمل حاجة.

لو عايز تتأكد بعد التثبيت: `free -h` و`swapon --show`.

## ٨. شغّل المثبّت

السطر اللي في ٧-٤ هو اللي بيشغّله. اللي هيحصل بعد ما تدوس **Enter**:

1. هيسألك باسورد `sudo` **مرة واحدة** → اكتب `<باسورد-أوبونتو>` (مش هتشوف الحروف، ده طبيعي).
2. هيطبع واحد من السطرين: **«اتعمل swap 4 جيجا»** أو **«swap موجود بالفعل»**.
3. بعدها خطوات التثبيت: **١٦ محطة**، كل واحدة بتطبع رقمها واسمها.

**ما تقفلش نافذة PuTTY وما تقفلش الجهاز** والتثبيت شغال. على جهاز 4 جيجا ممكن ياخد ساعة أو أكتر، ولو النت فصل شغّل نفس السطر تاني وهو بيكمّل من مكانه.

في الآخر دور على `DONE` أو تقرير `doctor.sh`، وبيانات الدخول بتتحفظ في `~/erpnext-passwords.txt` (القسم ٩).

## ٩. أول دخول للنظام

**بيانات الدخول بتتحفظ في `~/erpnext-passwords.txt`، والموقع بيفتح على `http://localhost:8000` من كروم على ويندوز.**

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

**خدمة ERPNext جوه أوبونتو بتقوم لوحدها مع كل تشغيل، والسكريبت بيعمل ده — مش محتاج تعمل حاجة.**

**الخطوة اللي هنا اختيارية وبتخص ويندوز نفسه:** اختصار يفتح كروم على `localhost:8000` أول ما ويندوز يشتغل. السكريبت مش بيعملها لأنه بيشتغل جوه أوبونتو مش على ويندوز.

**ولو مش عايز الاختصار، مفيش أي مشكلة** — هتفتح كروم بإيدك عادي.

### أ) تشغيل الـVM مع ويندوز من غير أي نافذة (ERPNext.vbs)

الاختصار العادي بيشتغل بدري أوي — قبل ما VirtualBox يجهّز نفسه — فمش بيشغّل الـVM. الحل اللي اشتغل: ملف **VBS** صغير في مجلد Startup بيشغّل الـVM في الخلفية، من غير أي نافذة تظهر.

**قبل ما تبدأ:** طريقة ملف `.bat` القديمة اتلغت. ويندوز ٧ مخبّي امتدادات الملفات، فالملف كان بيتحفظ `ERPNext.bat.txt` ويفتح في النوت باد بدل ما يشغّل حاجة. لو عندك الملف ده على الديسكتوب، امسحه.

1. اضغط **Win** واكتب `PowerShell`، وبعدين كليك يمين على **Windows PowerShell** → **Run as administrator**.
2. الصق الأوامر دي مرة واحدة (كليك يمين جوه الكونسول بيلصق):

```powershell
$sp = "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Startup"
Remove-Item "$sp\*" -Force -Recurse -ErrorAction SilentlyContinue
$vb = @("C:\Program Files\Oracle\VirtualBox\VBoxManage.exe","C:\Program Files (x86)\Oracle\VirtualBox\VBoxManage.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
if ($vb) {
  $l1 = 'Set sh = CreateObject("WScript.Shell")'
  $l2 = 'sh.Run """' + $vb + '"" startvm ""ERPNext"" --type headless", 0, False'
  Set-Content -Path "$sp\ERPNext.vbs" -Value @($l1,$l2) -Encoding ASCII
  Write-Host "OK -> $sp\ERPNext.vbs"
  Write-Host $l2
} else { Write-Host "VBoxManage not found" }
```

3. لازم تشوف سطرين: `OK -> ...\Startup\ERPNext.vbs` وبعده السطر اللي جوه الملف. لو طلع `VBoxManage not found`، يبقى VirtualBox مش في المسار المعتاد: دوّر على `VBoxManage.exe` وحدّد مساره في السطر بتاع `$vb`.

المحتوى النهائي للملف المفروض يبقى كده بالظبط:

```vbscript
Set sh = CreateObject("WScript.Shell")
sh.Run """C:\Program Files\Oracle\VirtualBox\VBoxManage.exe"" startvm ""ERPNext"" --type headless", 0, False
```

- الرقم `0` معناه **نافذة مخفية** — مفيش كونسول ولا أي حاجة تظهر.
- `False` معناه **مش بيستنى** الـVM يخلص تشغيل، فويندوز بيكمّل إقلاعه عادي.
- الاسم `ERPNext` لازم يبقى **نفس اسم الجهاز بالحرف** زي ما عملته في القسم ٥. لو سمّيته حاجة تانية، غيّره في الملف وفي السطر اللي طلعلك في PowerShell.

4. **اختبار فوري:** دوبل كليك على `ERPNext.vbs` اللي في مجلد Startup. مفيش حاجة هتظهر — ده الطبيعي. افتح **VirtualBox** من قائمة ابدأ، ولو لقيت الجهاز شغال (Running) يبقى تمام. والموقع هيفتح من لينك Tailscale بتاعك.

5. امسح من الديسكتوب أي `ERPNext.bat` أو `ERPNext.bat.txt` لو موجودين.

**مهم:** الأمر في خطوة ٢ بيمسح كل حاجة في مجلد Startup، فلو كنت عامل اختصار `ERPNext Server` أو ملف `.bat` قديم، اتشال لوحده. متعملش اتنين، لأنهم هيحاولوا يشغّلوا نفس الـVM مرتين والتاني هيفشل.

**ليه مش اختصار عادي:** الاختصار بيشتغل قبل ما VirtualBox يجهّز خدماته، فالـVM مش بيقوم. الـVBS بينفّذ أمر التشغيل مباشرة ومن غير نافذة، وده اللي اشتغل فعليًا.

### ب) اختصار يفتح كروم على الموقع (اختياري)

**اعمل الاختصار ده بعد خطوة ١٠-أ**، لأن أوامرها بتمسح محتوى مجلد Startup. اعمل اختصار في نفس المجلد (`shell:startup`)، وفي **Type the location of the item** اكتب:

```text
"C:\Program Files\Google\Chrome\Application\chrome.exe" http://localhost:8000
```

سمّيه `ERPNext` وخلص. خد بالك: كروم هيفتح على طول مع ويندوز، والـVM لسه بيقلع، فاستنى **3 دقايق** واعمل تحديث للصفحة لو ظهرت رسالة إن الموقع مش متاح.

## ١١. الأداء على جهاز 4 جيجا

الـVM مخصص له 2.5 جيجا فقط، وده أقل من الذاكرة المقترحة لـUbuntu Server. السكريبت يحذّر لما الرام قليلة، ويضبط ذاكرة قاعدة البيانات تلقائيًا حسب الرام المتاحة. ده لا يضمن سرعة عالية: بناء الواجهة والتقارير قد يكونوا بطيئين، وممكن Windows نفسه يبقى بطيئًا لأن المتاح له حوالي 1.5 جيجا.

- اقفل البرامج والتبويبات غير الضرورية في ويندوز قبل تشغيل التثبيت أو بناء الواجهة.
- خليك على 2560 MB للـVM، ولا تزودها على حساب ويندوز.
- خلي مساحة القرص كافية. قرص الـVM ديناميكي لكنه ممكن يكبر لحد 40 جيجا.
- لو فشل البناء بسبب نفاد الذاكرة، اترك الخطأ ظاهرًا، اقفل البرامج الأخرى، ثم شغّل المثبّت مرة أخرى؛ هو مصمم يكمل من المرحلة التي توقّف فيها.

## ١١-ب. لو الرام ضاقت أو البناء وقع (OOM)

علامات المشكلة: `Killed` وسط `bench build`، أو `Cannot allocate memory`، أو الجهاز بقى بطيء جدًا، أو الـVM قفل فجأة.

اتعامل بالترتيب ده:

1. **اتأكد إن الـswap شغال.** `free -h` و`swapon --show`. لو مفيش swap، شوف قسم المشاكل الشائعة.
2. **اقفل أي حاجة شغالة على ويندوز**: المتصفحات، واتساب، أي برنامج مش محتاجه. سيب للـVM أكبر رام ممكنة.
3. **شغّل المثبّت تاني**: نفس السطر اللي في ٧-٤ — مصمم يكمّل من المحطة اللي وقف عندها، مش من الأول.
4. **لو وقع في `bench build` بالتحديد**، جرّبه لوحده بعد ما تقفل كل حاجة:

   ```bash
   cd ~/frappe/frappe-bench && bench build
   ```

5. **زوّد الرام مؤقتًا** بس لو ويندوز عنده مساحة: اقفل الـVM، **Settings → System**، خلّي الذاكرة 3072 ميجا، شغّله، وكمّل. بعد ما تخلص رجّعها 2560.
6. **آخر حل:** ثبّت على جهاز تاني (ويندوز 10 أو لينكس) واستخدم كروم على ويندوز ٧ كشاشة بس، وافتح `http://<ip-الجهاز-التاني>:8000`.

**متزوّدش الرام فوق 2560 على جهاز 4 جيجا من غير ما تقفل ويندوز نفسه** — ويندوز هيعمل swap على القرص والجهاز هيبقى أبطأ من الأول.

## ١٢. فحص الأعطال باستخدام doctor.sh

**الفحص بيعمل تلقائي في آخر التثبيت، ولو حبيت تشغله تاني في أي وقت: `bash ~/doctor.sh`.**

الفحص التلقائي في آخر التثبيت بيشتغل في **وضع القراءة فقط** — بيقرأ ويطبع بس، من غير ما يغيّر أي حاجة. أما `bash ~/doctor.sh` فبيفحص **ويصلّح** لوحده.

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

## ١٤-ب. فتح الموقع من الموبايل (Tailscale)

**المثبت بيعمل ده أوتوماتيك — مش محتاج تعمل حاجة.** في آخر التثبيت:

- بيخلّي الـweb يسمع على **`0.0.0.0:8000`** بدل `127.0.0.1` (بيعدّل سطر `web` في `Procfile` وياخد نسخة في `Procfile.bak` ويعيد تشغيل الخدمة).
- بيفعّل **Tailscale Serve** (وصول **خاص** بحساب Tailscale، مش على الإنترنت) على بورت 8000.
- بيطبع اللينك في الآخر، وبيكتب كل الروابط في ملف:

```text
~/erpnext-links.txt
```

**مثال اللي هتلاقيه في الملف:**

```text
من نفس الجهاز:          http://localhost:8000
داخل حساب Tailscale:    https://erp-vm.tailxxxx.ts.net
عام (Funnel، مقفول):    شغّله بـ: sudo tailscale funnel --bg 8000
```

### إزاي تفتحه من الموبايل

1. ثبّت تطبيق **Tailscale** على الموبايل.
2. سجّل دخول بنفس الحساب اللي عملته في التثبيت.
3. افتح اللينك اللي في `~/erpnext-links.txt` (اللي بيبدأ بـ`https://...ts.net`). بيشتغل من أي جهاز داخل نفس الحساب.

### أوامر التحقق (لو حابب تتأكد بنفسك)

**١) البورت بيسمع فين:**

```bash
ss -ltnp | grep 8000
```

- `127.0.0.1:8000` → الجهاز بس (يعني التعديل ما اشتغلش).
- `0.0.0.0:8000` → كل الواجهات، وده المطلوب.

**٢) الموقع بيرد على الجهاز نفسه:**

```bash
curl -I http://localhost:8000
```

المفروض `HTTP/1.1 200 OK` (أو 302 لو بيحوّل لصفحة الدخول).

**٣) لينك Serve شغال ولا لأ:**

```bash
sudo tailscale serve status
```

**٤) حالة الخدمة:**

```bash
systemctl status erpnext --no-pager | head -n5
```

### لو حبيت تعملها بإيدك (خطة بديلة)

**أ) خلّي البورت يسمع على كل الواجهات:**

```bash
cd ~/frappe/frappe-bench
grep '^web:' Procfile
```

لو السطر `web: bench serve --port 8000`، نفّذ:

```bash
cp Procfile Procfile.bak
sed -i 's#^web: bench serve --port 8000$#web: bench serve --host 0.0.0.0 --port 8000#' Procfile
sudo systemctl restart erpnext
```

**ب) فعّل Serve:**

```bash
sudo tailscale serve --bg 8000
sudo tailscale serve status
```

**ج) لو ظهرت «Site not found»:**

```bash
cd ~/frappe/frappe-bench && bench use site1.local
sudo systemctl restart erpnext
```

### Funnel (وصول عام) — اختياري

لو عايز لينك يفتح من أي موبايل من غير تطبيق Tailscale:

```bash
sudo tailscale funnel --bg 8000
sudo tailscale funnel status
```

**تحذير:** Funnel بيفتح الموقع **على الإنترنت لأي حد يعرف اللينك** — والموقع فيه حسابات مالية. لو مش محتاجه، اقفله:

```bash
sudo tailscale funnel --bg off
```

## المشاكل الشائعة وحلولها

دي كل عقبة قابلتنا فعلًا وإحنا بنجهّز الجهاز، بالرسالة اللي ظهرت بالحرف والحل. لو إنت عند إبراهيم أو أي جهاز تاني، اقرا البند اللي شبه مشكلتك الأول.

### ١) VirtualBox 7 مش بيشتغل على ويندوز ٧ كـhost

**المشكلة:** VirtualBox 7 بيدعم ويندوز 10 و11 بس، فمش هيتثبت على ويندوز 7 كجهاز مضيف.
**الحل:** استخدم **VirtualBox 6.1.50**. متستخدمش **6.1.46** (بسببها شاشة زرقاء BSOD)، و**6.1.45 مش موجودة أصلًا** في أرشيف أوراكل.

### ٢) شاشة الذاكرة بتاخد 1024 الافتراضية

**المشكلة:** شاشة الذاكرة بتفتح على `1024 MB`، ولو سيبتها الجهاز هيبقى بطيء جدًا والبناء ممكن يقع.
**الحل:** اكتب `2560` في الخانة. ولو جهازك فيه 8 جيجا، **لسه حط 2560** عشان تحاكي جهاز إبراهيم وتشوف نفس اللي هو هيشوفه.

### ٣) شاشة المعالج بتاخد 1 CPU

**المشكلة:** القيمة الافتراضية `1 CPU`، والبناء محتاج أكتر.
**الحل:** زوّدها لـ`2` بسهم الزيادة (السهم اللي على اليمين).

### ٤) نسيت تركيب ملف الأوبونتو في الجهاز

**المشكلة:** الجهاز بيقلع ومفيش حاجة، أو بيقول مفيش نظام.
**الحل:** **Settings → Storage → Controller IDE → Empty → أيقونة الاسطوانة (CD) → Choose a disk file**، واختار ملف الـISO بتاع أوبونتو.

### ٥) رسالة remove the installation medium بعد التثبيت

**الرسالة اللي ظهرت:**

```text
Please remove the installation medium, then press ENTER
Failed unmounting cdrom.mount
```

**الحل:** من نافذة VirtualBox: **Devices → Optical Drives → Remove disk from virtual drive**، وبعدها اضغط **Enter** في شاشة أوبونتو.
**ملاحظة:** رسالة `Failed unmounting cdrom.mount` **مش خطأ حقيقي**، بتحصل لأن القرص اتشال من تحت النظام — كمّل عادي.

### ٦) شاشة تقسيم القرص

**المشكلة:** خايف تختار غلط في شاشة الـstorage.
**الحل:** سيب **Use an entire disk** و**LVM** زي ما هما، وسيب التشفير (encryption) **فاضي**.
**ملاحظة:** أوبونتو بيخصص حوالي **19 جيجا** للـ`/` من الـ40 جيجا، وده كفاية.

### ٧) مفيش ماوس ولا واجهة رسومية

**المشكلة:** الشاشة نص أسود، مفيش ماوس ولا أيقونات، وتحس إن التثبيت باظ.
**الحل:** ده طبيعي. أوبونتو Server مفيهاش واجهة رسومية أصلًا، وكل الشغل بالأوامر.

### ٨) مفيش لصق في كونسول VirtualBox

**المشكلة:** `Ctrl+V` و`Ctrl+Shift+V` مش بيشتغلوا، والـ**Shared Clipboard** محتاج واجهة رسومية عشان يشتغل، وإحنا مش مركّبين واجهة.
**الحل:** استخدم **SSH وPuTTY** زي القسم ٧. بعدها اللصق كليك يمين.

### ٩) Unit file ssh.service does not exist

**الرسالة اللي ظهرت:**

```text
Unit file ssh.service does not exist
```

**المشكلة:** الأمر `sudo systemctl enable --now ssh` بيرفض يشتغل بعد تثبيت `openssh-server` على طول.
**الحل:** نفّذ `sudo systemctl daemon-reload` **الأول**، وبعدها `sudo systemctl enable --now ssh` تاني.

### ١٠) Invalid operation install-y

**الرسالة اللي ظهرت:**

```text
E: Invalid operation install-y
```

**المشكلة:** ناقصة مسافة بين `install` و`-y`.
**الحل:** اكتب `sudo apt install -y openssh-server` (مسافة قبل `-y`).

### ١١) mount -t vboxsf بيفشل

**الرسالة اللي ظهرت:**

```text
mounting failed with the error: No such file or directory
Host rejected mount with error -2
```

**المشكلة:** المجلد المشترك مش مضاف أصلًا في VirtualBox، أو المسار اللي في الـHost مش موجود على الجهاز.
**الحل:** **Devices → Shared Folders → Shared Folders Settings**، ضيف المجلد، واتأكد إن **Folder Path** موجود فعلًا على ويندوز (افتحه من ويندوز الأول).

### ١٢) اسم المجلد المشترك لازم يطابق الأمر بالحرف

**المشكلة:** لينكس حساس لحالة الحروف، فلو اسم المشاركة مش زي اللي في الأمر بالظبط، الربط بيفشل.
**الحل:** في الدليل ده اسم المشاركة `erpnext-share` والمجلد على ويندوز `ERPNext-Transfer`. لو سمّيت المشاركة باسم تاني (مثلًا `ERPNext-Transfer`)، الأمر يبقى:

```bash
sudo mount -t vboxsf ERPNext-Transfer /mnt
```

اعرف الاسم الحقيقي للمشاركة من:

```bash
ls /media
```

هتلاقي مجلد اسمه `sf_<اسم-المشاركة>`.

### ١٣) Permission denied على /media/sf_*

**الرسالة اللي ظهرت:**

```text
Permission denied
```

**المشكلة:** مجلدات المشاركة ملك `root` ومجموعة `vboxsf`، والمستخدم العادي مش عضو فيها.
**الحل:** استخدم `sudo` مع الأمر، أو ضيف المستخدم للمجموعة:

```bash
sudo usermod -aG vboxsf <اسم-اليوزر-في-أوبونتو>
```

**بدّل `<اسم-اليوزر-في-أوبونتو>` باسم اليوزر بتاعك**، وبعدها اعمل خروج ودخول تاني (أو `sudo reboot`) عشان الصلاحية تتطبّق.

### ١٤) لينك raw من جيت هاب بيفتح الملف كنص

**المشكلة:** لينك `raw.githubusercontent.com` بيعرض الملف في المتصفح كنص، مش بينزّله، والملف بيتحفظ غلط.
**الحل:** استخدم لينك الـ**Release asset**:

```text
https://github.com/saifelsheikh300/erpnext/releases/download/installer-latest/install-bench-ubuntu.sh
```

### ١٥) أي أمر فيه /home/saif أو id -u saif بيفشل عند إبراهيم

**المشكلة:** اسم المستخدم في جهازك مش زي جهاز إبراهيم، فأي مسار ثابت بيفشل.
**الحل:** استخدم `$HOME` و`$(id -u)` بدل الأسماء الثابتة. المثبّت في الريبو متعدّل خلاص وبيستخدم `$HOME` و`$USER`، فشغّله زي ما هو.

### ١٦) الموقع شغال بس الشريط العلوي (البار اللي فوق) مش ظاهر

**المشكلة:** كل حاجة بتشتغل — الـWorkspaces والقوايم والفورم — بس الشريط العلوي اللي فيه البحث والجرس وصورة المستخدم مش موجود خالص.
**السبب:** في Frappe v15 الشريط ده بيتبني في `desk.js` بشرط واحد:

```js
if (frappe.boot && frappe.boot.home_page !== "setup-wizard") {
    frappe.frappe_toolbar = new frappe.ui.toolbar.Toolbar();
}
```

وقيمة `home_page` بتتقرأ من إعداد اسمه `desktop:home_page`. لو الـsetup wizard ما اكتملش على السايت، القيمة بتفضل `setup-wizard` → الشريط ما بيتبنيش، من غير أي رسالة خطأ.
**الحل** (٣ أوامر في كونسول الأوبونتو):

```bash
cd ~/frappe/frappe-bench
bench --site site1.local execute frappe.db.set_default --kwargs "{'key':'desktop:home_page','value':'workspace'}"
bench --site site1.local execute frappe.db.set_value --kwargs "{'doctype':'Installed Application','name':'erpnext','fieldname':'is_setup_complete','value':1}"
bench --site site1.local clear-cache
```

وبعدها اعمل تحديث للمتصفح بـ`Ctrl+Shift+R`. المثبّت من إصدار ٢٣ ديسمبر بيعمل الخطوة دي لوحده، و`doctor.sh` بيكشف الحالة دي ويصلّحها بـ`--repair`.
**للتأكد بسرعة:** افتح الموقع، `F12` → `Console`، واكتب `frappe.boot.home_page` — لو طلع `setup-wizard` يبقى ده السبب.

### ١٧) دوبل كليك على ملف التشغيل فتح النوت باد بدل ما يشغّل الجهاز

**المشكلة:** ويندوز ٧ مخبّي امتدادات الملفات، فالملف اتحفظ `ERPNext.bat.txt` (أو `ERPNext.vbs.txt`) وفتح في النوت باد.
**الحل:** امسح الملف، واعمل الطريقة اللي في ١٠-أ بالأوامر الجاهزة. الأوامر بتكتب الملف من PowerShell، فمفيش امتداد غلط ولا نوت باد.

## روابط مرجعية

- [VirtualBox 6.1.50 downloads](https://download.virtualbox.org/virtualbox/6.1.50/)
- [VirtualBox 6.1: أنظمة المضيف وخطوات التثبيت](https://docs.oracle.com/en/virtualization/virtualbox/6.1/user/installation.html)
- [VirtualBox 6.1: إعدادات الشبكة وتحويل المنافذ](https://docs.oracle.com/en/virtualization/virtualbox/6.1/user/networkingdetails.html)
- [VirtualBox 6.1: أمر بدء الجهاز headless](https://docs.oracle.com/en/virtualization/virtualbox/6.1/user/vboxmanage.html)
- [Ubuntu Server 24.04.5 ISO](https://releases.ubuntu.com/24.04/ubuntu-24.04.5-live-server-amd64.iso)
- [متطلبات Ubuntu Server 24.04](https://ubuntu.com/server/docs/reference/installation/system-requirements/)
- [Frappe Framework: التثبيت والمتطلبات](https://docs.frappe.io/framework/user/en/installation)

<!-- Commit message: Add complete Windows 7 VirtualBox and Ubuntu Server ERPNext setup guide -->
