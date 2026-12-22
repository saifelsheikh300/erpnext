**الريبو:** <https://github.com/saifelsheikh300/erpnext>

# ويندوز ٧: تثبيت ERPNext في Ubuntu Server داخل VirtualBox

الدليل ده لجهاز Windows 7 ‏64-bit فيه 4 جيجا رام. هنشغّل ERPNext في Ubuntu Server من غير سطح مكتب، داخل جهاز افتراضي اسمه `ERPNext`، ونفتح شاشة النظام من متصفح ويندوز.

**قبل ما تبدأ:** Windows 7 وVirtualBox 6.1.50 وبرامج التصفح القديمة لم تعد مسارًا آمنًا ومدعومًا للاستخدام اليومي. VirtualBox 6.1.50 آخر إصدار 6.1 معروف إنه يشتغل على Windows 7، لكن Windows 7 مش نظام مضيف مدعوم رسميًا، وقد يفشل فحص الحماية (hardening). لو ظهرت رسالة hardening أو فشل تشغيل الجهاز، شوف قسم البدائل في آخر الدليل. لا تفتح منفذ النظام على الإنترنت.

## ١. المتطلبات

- Windows 7 بنسخة 64-bit، ومعالج يدعم Intel VT-x أو AMD-V، وتكون خاصية المحاكاة الافتراضية مفعّلة من BIOS/UEFI.
- 4 جيجا رام. هنخصص ٢٥٦٠ ميجا للـVM، والباقي لويندوز. اقفل البرامج والتبويبات غير الضرورية وقت التثبيت.
- 30 جيجا مساحة فاضية على الأقل. 40 جيجا أو أكثر أريح أثناء تنزيل ملف Ubuntu وبناء النظام.
- إنترنت أثناء تنزيل الملفات والتثبيت الأول. التثبيت طويل، وقد يستغرق ساعات على جهاز 4 جيجا.
- حساب GitHub عنده صلاحية قراءة الريبو الخاص `saifelsheikh300/erpnext` لتنزيل ملف التثبيت.

Ubuntu Server 24.04 نفسه يقترح 3 جيجا رام أو أكثر، والقرص المقترح 25 جيجا أو أكثر. إعداد الـVM هنا أقل من توصية الذاكرة، لذلك توقّع بطئًا واحتمال توقف البناء إذا نفدت الذاكرة. [متطلبات Ubuntu Server الرسمية](https://ubuntu.com/server/docs/reference/installation/system-requirements/).

## ٢. نزّل VirtualBox 6.1.50

دوس على اللينك الأول يبدأ التحميل على طول، وبعد ما تثبته دوس على التاني لو عايز توصّل فلاشة USB بالجهاز الافتراضي.

1. [تنزيل VirtualBox 6.1.50 لويندوز — ملف التثبيت، حوالي 107 ميجا](https://download.virtualbox.org/virtualbox/6.1.50/VirtualBox-6.1.50-161033-Win.exe)
2. [تنزيل Extension Pack — اختياري، حوالي 11 ميجا، بيدي دعم USB 2.0/3.0 للجهاز الافتراضي](https://download.virtualbox.org/virtualbox/6.1.50/Oracle_VM_VirtualBox_Extension_Pack-6.1.50-161033.vbox-extpack)
3. افتح ملف التثبيت، وكمّل **Next** ثم **Install**. وافق على تثبيت تعريف الشبكة لما يسألك. ممكن يفصل الإنترنت ثواني وقت تثبيت تعريف الشبكة.
4. لو طلب إعادة تشغيل ويندوز، اعملها قبل ما تكمل.
5. لو نزّلت Extension Pack: افتح VirtualBox، وبعدين **File → Preferences → Extensions**، واضغط **+** واختار الملف اللي نزّلته.

> باقي الملفات (نسخ لينكس وماك، وملف `SHA256SUMS`) في [مجلد VirtualBox 6.1.50 الرسمي](https://download.virtualbox.org/virtualbox/6.1.50/).

> النسخة قديمة ومش بتتلقى تحديثات أمان حديثة. ما تستخدمهاش لتشغيل أجهزة افتراضية من مصادر مجهولة.

## ٣. نزّل Ubuntu Server

افتح الرابط المباشر ده. المفروض يبدأ تنزيل الملف فورًا:

[تنزيل Ubuntu Server 24.04.5 لـ64-bit (حوالي 3.8 جيجا)](https://releases.ubuntu.com/24.04/ubuntu-24.04.5-live-server-amd64.iso)

ده **Ubuntu Server**، مش Ubuntu Desktop. ما تختارش ملفًا فيه كلمة `desktop`.

## ٤. نزّل ملف المثبّت من الريبو الخاص وانقله للـVM

المثبّت موجود في جذر الريبو واسمه الحقيقي `install-bench-ubuntu.sh`.

أسهل طريقة: انسخ ملف `install-bench-ubuntu.sh` اللي معاك على فلاشة USB، وحطه في مجلد `C:\ERPNext-Transfer` على ويندوز. (لو مش معاك، نزّله من صفحة الريبو على GitHub وأنت مسجل بحساب عنده صلاحية قراءة.)

1. في VirtualBox، بعد إنشاء الجهاز الافتراضي وقبل تثبيت Ubuntu أو بعد إطفائه، افتح **Settings → Shared Folders**، وأضف مجلد `C:\ERPNext-Transfer` باسم `erpnext-share`. اختار **Auto-mount** و**Make Permanent**.
2. بعد بدء Ubuntu، ثبّت أدوات المجلد المشترك. لو ظهرت رسالة إن VirtualBox Guest Additions مش متوافقة، استخدم ISO Guest Additions المطابق لنسخة المضيف 6.1.50 من [مجلد Oracle الرسمي](https://download.virtualbox.org/virtualbox/6.1.50/) بدل تثبيت إصدار مختلف.

## ٥. أنشئ الجهاز الافتراضي واضبط الشبكة

1. افتح VirtualBox واضغط **New**. اكتب الاسم `ERPNext`.
2. اختار نوع **Linux** وإصدار **Ubuntu (64-bit)**.
3. خصص **2560 MB** من الذاكرة. ما ترفعهاش على جهاز 4 جيجا، لأن ويندوز نفسه محتاج جزءًا منها.
4. أنشئ قرصًا جديدًا بصيغة **VDI**، واختار **Dynamically allocated**، والحجم **25 GB**. القرص هيكبر تدريجيًا لحد الحجم ده.
5. قبل أول تشغيل، افتح إعدادات الجهاز **Settings → System → Processor**، وخلي عدد المعالجات **2 CPUs**.
6. افتح **Settings → Network → Adapter 1**، فعّل كرت الشبكة واختار **NAT**.
7. من **Advanced → Port Forwarding** أضف قاعدة:
   - **Name:** ERPNext
   - **Protocol:** TCP
   - **Host IP:** `127.0.0.1`
   - **Host Port:** `8000`
   - **Guest IP:** اتركه فاضي
   - **Guest Port:** `8000`

القاعدة دي بتخلي المتصفح على نفس جهاز ويندوز يفتح النظام من `http://localhost:8000`، من غير ما نعرّضه للشبكة أو الإنترنت.

## ٦. ثبّت Ubuntu Server 24.04

1. شغّل الجهاز الافتراضي. لو طلب ملف ISO، اختار `ubuntu-24.04.5-live-server-amd64.iso` اللي نزلته.
2. في شاشة البداية اختار **Try or Install Ubuntu Server** ثم **Enter**.
3. اختار اللغة **English**. الشرح وأسماء القوائم هنا بالإنجليزي.
4. اختار تخطيط لوحة المفاتيح **English (US)**. لو ظهرت شاشة اختبار، اقبل التخطيط.
5. عند نوع التثبيت اختار **Ubuntu Server** العادي، وليس **Ubuntu Server (minimized)**.
6. في إعداد الشبكة اترك الاختيار التلقائي DHCP كما هو، ما لم تظهر رسالة خطأ. الجهاز يحتاج اتصال الإنترنت لتنزيل الحزم.
7. شاشة **Configure proxy**: اتركها فاضية واضغط **Done**.
8. شاشة **Ubuntu archive mirror**: اترك العنوان الافتراضي واضغط **Done**.
9. في التخزين اختار **Use an entire disk**. تأكد إن القرص المعروض هو قرص الـVM الافتراضي، حجمه 25 جيجا تقريبًا. لا يوجد في هذه الخطوة أي قرص ويندوز حقيقي داخل الـVM. وافق على ملخص التغييرات بالضغط على **Done** ثم **Continue**.
10. في إعداد الملف الشخصي اكتب الاسم `saif` واسم الجهاز `erpnext` واسم المستخدم `saif`. اختار كلمة مرور قوية لأوبونتو واكتبها مرتين. كلمة المرور لا تظهر أثناء الكتابة، وده طبيعي.
11. في شاشة **SSH Setup** اترك تثبيت OpenSSH Server غير محدد، ثم **Done**.
12. في **Featured Server Snaps** لا تختار أي حزم إضافية، واضغط **Done**.
13. انتظر اكتمال التثبيت. عند **Reboot Now** اضغط **Enter**. إذا طلب إزالة وسيط التثبيت، من قائمة نافذة الـVM اختار **Devices → Optical Drives → Remove disk from virtual drive**، ثم اضغط **Enter**.
14. بعد إعادة التشغيل سجّل الدخول باسم `saif` وكلمة مرور Ubuntu التي اخترتها.

## ٧. أول أوامر بعد إعادة تشغيل Ubuntu

أول أمر تكتبه بعد تسجيل الدخول هو تحديث قائمة الحزم:

```bash
sudo apt update
```

لو سأل عن كلمة المرور، اكتب كلمة مرور المستخدم `saif` واضغط Enter. مش هتشوف الحروف أثناء الكتابة.

بعدها ثبّت أدوات المجلد المشترك:

```bash
sudo apt install -y virtualbox-guest-utils
```

اعمل نقطة تركيب للمجلد:

```bash
sudo mkdir -p /mnt/hostshare
```

اربط مجلد ويندوز داخل Ubuntu:

```bash
sudo mount -t vboxsf -o uid=$(id -u saif),gid=$(id -g saif) erpnext-share /mnt/hostshare
```

انسخ ملف المثبّت إلى مجلد المستخدم:

```bash
cp /mnt/hostshare/install-bench-ubuntu.sh ~/install-bench-ubuntu.sh
```

اتأكد إن الملف موجود واسمه صحيح:

```bash
ls -lh ~/install-bench-ubuntu.sh
```

لو ظهر خطأ `vboxsf` غير معروف، فـGuest Additions مش متثبتة أو مش شغالة. من نافذة VirtualBox اختار **Devices → Insert Guest Additions CD Image**، ثم راجع خطوات Guest Additions في [دليل VirtualBox الرسمي](https://www.virtualbox.org/manual/ch04.html)، واستخدم ISO المطابق لنسخة المضيف 6.1.50. ارجع وجرب أمر الربط تاني بعد تثبيت الإضافات وإعادة تشغيل Ubuntu.

## ٨. شغّل المثبّت

اتأكد إن الإنترنت شغال. شغّل المثبّت من حساب `saif`، مش من جلسة root:

```bash
bash ~/install-bench-ubuntu.sh
```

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
3. على ويندوز افتح Chrome واكتب:

```text
http://localhost:8000
```

4. سجّل الدخول بـ`Administrator` وكلمة المرور التي طبعها المثبّت. افتح الملف `~/erpnext-passwords.txt` داخل Ubuntu لو احتجت ترجع لكلمات المرور.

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

بعد تسجيل الدخول إلى ويندوز، سيبدأ الجهاز الافتراضي في الخلفية. انتظر **3 دقائق** قبل فتح المتصفح. إذا لم يوجد الملف في المسار أعلاه، ابحث عن `VBoxManage.exe` في مجلد تثبيت VirtualBox وعدّل مسار الملف الأول فقط.

## ١١. الأداء على جهاز 4 جيجا

الـVM مخصص له 2.5 جيجا فقط، وده أقل من الذاكرة المقترحة لـUbuntu Server. السكريبت يحذّر لما الرام قليلة، ويضبط ذاكرة قاعدة البيانات تلقائيًا حسب الرام المتاحة. ده لا يضمن سرعة عالية: بناء الواجهة والتقارير قد يكونوا بطيئين، وممكن Windows نفسه يبقى بطيئًا لأن المتاح له حوالي 1.5 جيجا.

- اقفل البرامج والتبويبات غير الضرورية في ويندوز قبل تشغيل التثبيت أو بناء الواجهة.
- خليك على 2560 MB للـVM، ولا تزودها على حساب ويندوز.
- خلي مساحة القرص كافية. قرص الـVM ديناميكي لكنه ممكن يكبر لحد 25 جيجا.
- لو فشل البناء بسبب نفاد الذاكرة، اترك الخطأ ظاهرًا، اقفل البرامج الأخرى، ثم شغّل المثبّت مرة أخرى؛ هو مصمم يكمل من المرحلة التي توقّف فيها.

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
