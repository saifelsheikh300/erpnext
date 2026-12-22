**الريبو:** <https://github.com/saifelsheikh300/erpnext>

# ERPNext v15 على ويندوز عن طريق WSL2: التثبيت خطوة بخطوة

الدليل ده بيبدأ **من صفر**: جهاز ويندوز مفيهوش أوبونتو ولا WSL ولا أي حاجة من ERPNext. لو عندك حاجة متثبتة خلاص، فيه سطر في أول قسم بيقولك تتخطى إيه.

فيه طريقتين، والاتنين بيعملوا نفس الشغل بالظبط:

1. **الطريقة السريعة: من صفر.** سبع خطوات، آخرها أمر واحد بيعمل المحطة ١ لـ١٣ لوحده. دي اللي تبدأ بيها.
2. **الخطوات بإيدك.** ٧٤ خطوة مرقّمة تحت، كل خطوة أمر واحد في سطر. استخدمها لو السكربت فشل، أو لو عايز تعمل كل حاجة بإيدك وتشوفها بتشتغل.

في الحالتين كل خطوة ليها سطر «تأكد» تقيس بيه إنها نجحت. لو حاجة وقفت، متكملش، شوف قسم «لو حصلت مشكلة» اللي بعد المحطة.

**اللي هينزل في الآخر:** ERPNext v15 شغال على `http://localhost:8000`، وتطبيق `easyorders_bridge` بتاعنا مركّب عليه، والموقع بيقوم لوحده كل ما تفتح الجهاز، وتقدر تفتحه من أي جهاز بلينك ثابت وإنت بره البيت.

---

## المحتويات

- [الطريقة السريعة: من صفر](#الطريقة-السريعة-من-صفر)
- [لو السكربت فشل](#لو-السكربت-فشل)
- [تنزيل السكربت الصح حسب جهازك](#تنزيل-السكربت-الصح-حسب-جهازك)
- [قبل ما تبدأ](#قبل-ما-تبدأ)
- [لو الجهاز لينكس أو ويندوز ٧](#لو-الجهاز-لينكس-أو-ويندوز-٧-أوبونتو-مباشرة-أو-جوه-فيرتوال)
- [خريطة الطريق](#خريطة-الطريق)
- [المحطة ١: نضّف التثبيت القديم](#المحطة-١-نضّف-التثبيت-القديم)
- [المحطة ٢: WSL وأوبونتو](#المحطة-٢-wsl-وأوبونتو)
- [المحطة ٣: حزم أوبونتو والخدمات](#المحطة-٣-حزم-أوبونتو-والخدمات)
- [المحطة ٤: الباسوردات و MariaDB](#المحطة-٤-الباسوردات-و-mariadb)
- [المحطة ٥: node و yarn](#المحطة-٥-node-و-yarn)
- [المحطة ٦: uv و bench](#المحطة-٦-uv-و-bench)
- [المحطة ٧: نزّل frappe و erpnext](#المحطة-٧-نزّل-frappe-و-erpnext)
- [المحطة ٨: bench init](#المحطة-٨-bench-init)
- [المحطة ٩: اعمل الموقع](#المحطة-٩-اعمل-الموقع)
- [المحطة ١٠: ركّب erpnext](#المحطة-١٠-ركّب-erpnext)
- [المحطة ١١: ركّب easyorders_bridge](#المحطة-١١-ركّب-easyorders_bridge)
- [المحطة ١٢: migrate و build](#المحطة-١٢-migrate-و-build)
- [المحطة ١٣: التشغيل التلقائي وأول دخول](#المحطة-١٣-التشغيل-التلقائي-وأول-دخول)
- [المحطة ١٤: لينك ثابت تفتح بيه النظام من أي جهاز](#المحطة-١٤-لينك-ثابت-تفتح-بيه-النظام-من-أي-جهاز)
- [لو وقفت في النص](#لو-وقفت-في-النص)
- [HRMS: متعملهاش دلوقتي](#hrms-متعملهاش-دلوقتي)
- [الملفات في الريبو](#الملفات-في-الريبو)
- [حالة التجربة](#حالة-التجربة)

---

## الطريقة السريعة: من صفر

السبع خطوات دي بتوديك من ويندوز نضيف لـERPNext شغال. كل خطوة أمر واحد، ومفيش أي حاجة مفترضة إنها متثبتة عندك.

### ١. في PowerShell كمسؤول: ثبّت WSL وأوبونتو

```powershell
wsl --install -d Ubuntu-24.04
```

**تأكد:** رسالة إن التنزيل بدأ. لو `wsl` مش موجود أصلًا، شغّل `wsl --update` وبعدها كرر الأمر. لو واقف عند 0%، شغّل `wsl --install --web-download -d Ubuntu-24.04`.

### ٢. اعمل ريستارت للجهاز

**تأكد:** بعد ما الجهاز يقوم، `wsl -l -v` في PowerShell بيوريك `Ubuntu-24.04` وجنبها `2`.

### ٣. افتح Ubuntu من قائمة ابدأ

أول مرة هيسألك على **اسم مستخدم** و**باسورد** لأوبونتو. الاسم خليه `saif`. الباسورد مش بيظهر وإنت بتكتبه، وده طبيعي.

**تأكد:** السطر بقى شكله `saif@DESKTOP-XXXX:~$`. ده الشباك اللي هتشتغل فيه.

### ٤. نزّل الملفين من كروم على ويندوز

- **السكربت:** افتح <https://github.com/saifelsheikh300/erpnext/blob/main/install-erpnext-wsl.sh> واضغط زر التنزيل (⤓) اللي فوق يمين الملف.
- **ريبو التطبيق:** افتح <https://github.com/saifelsheikh300/erpnext/archive/refs/heads/main.zip>، ده بينزّل على طول وإنت داخل بحسابك.

**تأكد:** في `Downloads` فيه ملفين: `install-erpnext-wsl.sh` و`erpnext-main.zip`. سيب الـZIP مكانه، السكربت بيدوّر عليه هناك.

### ٥. في شباك أوبونتو: أمر واحد

```bash
cp "/mnt/c/Users/kanare/Downloads/install-erpnext-wsl.sh" ~ && bash ~/install-erpnext-wsl.sh
```

هيطلب باسورد sudo **مرة واحدة** (باسورد يوزر أوبونتو). بعد كده سيبها تخلص لوحدها، وهو بيطبع رقم كل مرحلة من ١٤.

**تأكد:** آخر حاجة هتطبع هي الملخص، وفيه `لينك النظام: http://localhost:8000` والمستخدم والباسورد.

> اسم يوزر ويندوز عندك مش `kanare`؟ اكتب `ls /mnt/c/Users` وشوف الاسم، وحطه مكان `kanare` في الأمر.

### ٦. شوف الباسوردات

```bash
cat ~/erpnext-passwords.txt
```

**تأكد:** فيه سطرين، `DBPASS` و`ADMINPASS`. التاني هو باسورد الدخول على ERPNext.

### ٧. افتح النظام

من متصفح ويندوز: <http://localhost:8000>

المستخدم `Administrator`، والباسورد من الملف.

**تأكد:** صفحة تسجيل الدخول ظهرت، ودخلت وشفت القائمة الجانبية.

بعد كده اللي فاضل حاجتين اختياريين: [المحطة ١٤](#المحطة-١٤-لينك-ثابت-تفتح-بيه-النظام-من-أي-جهاز) لو عايز لينك من الموبايل وإنت بره، وإعداد الشركة من داخل النظام.

**مش لازم تبدأ من الأول في الحالات دي:**

- **أوبونتو متثبت عندك خلاص:** متعملش ١ و٢ و٣، ابدأ من خطوة ٤.
- **فيه تثبيت ERPNext قديم على الجهاز:** اعمل [المحطة ١](#المحطة-١-نضّف-التثبيت-القديم) الأول (مسح التثبيت القديم)، وبعدها ارجع هنا.
- **جهازك لينكس مش ويندوز:** شوف [تنزيل السكربت الصح حسب جهازك](#تنزيل-السكربت-الصح-حسب-جهازك) تحت.
- **ويندوز ٧:** الـWSL مش موجود عليه، شوف [لو الجهاز لينكس أو ويندوز ٧](#لو-الجهاز-لينكس-أو-ويندوز-٧-أوبونتو-مباشرة-أو-جوه-فيرتوال).

---

## لو السكربت فشل

السكربت مكتوب إنه يقف ويقولك هو في أنهي مرحلة، والأمر اللي فشل، وكود الخروج. أول حاجة تعملها:

**شغّله تاني.**

```bash
bash ~/install-erpnext-wsl.sh
```

هو بيكمّل من مكانه: بيتخطى كل حاجة خلصت (الباسوردات، الـbench، الموقع، التطبيقات) وبيكمل من اللي وقف عنده. أغلب المشاكل بتحل بتشغيل تاني، خصوصًا لو السبب تنزيل اتقطع أو حزمة ما اتنزلتش.

لو وقف تاني في نفس المرحلة، يبقى تكمّل بالخطوات بإيدك. **الخطوات بتعمل نفس الشغل بالظبط**، والسكربت بيسيب كل اللي خلص في مكانه، فمش هتعيد حاجة.

خد رقم المرحلة من الرسالة، وافتح المحطة المقابلة ليها:

| مرحلة السكربت | المحطة في الدليل |
| --- | --- |
| 0 فحص الجهاز | [قبل ما تبدأ](#قبل-ما-تبدأ) |
| 1 الحزم | [المحطة ٣](#المحطة-٣-حزم-أوبونتو-والخدمات) |
| 2 الخدمات (MariaDB و Redis و cron) | [المحطة ٣](#المحطة-٣-حزم-أوبونتو-والخدمات) |
| 3 الباسوردات | [المحطة ٤](#المحطة-٤-الباسوردات-و-mariadb) |
| 4 ضبط MariaDB root | [المحطة ٤](#المحطة-٤-الباسوردات-و-mariadb) |
| 5 node و yarn | [المحطة ٥](#المحطة-٥-node-و-yarn) |
| 6 uv و bench | [المحطة ٦](#المحطة-٦-uv-و-bench) |
| 7 تنزيل المصادر | [المحطة ٧](#المحطة-٧-نزّل-frappe-و-erpnext) |
| 8 bench init | [المحطة ٨](#المحطة-٨-bench-init) |
| 9 إنشاء الموقع | [المحطة ٩](#المحطة-٩-اعمل-الموقع) |
| 10 erpnext | [المحطة ١٠](#المحطة-١٠-ركّب-erpnext) |
| 11 easyorders_bridge والأنيميشن | [المحطة ١١](#المحطة-١١-ركّب-easyorders_bridge) |
| 12 migrate و build | [المحطة ١٢](#المحطة-١٢-migrate-و-build) |
| 13 التشغيل التلقائي | [المحطة ١٣](#المحطة-١٣-التشغيل-التلقائي-وأول-دخول) |
| 14 الملخص | [المحطة ١٣](#المحطة-١٣-التشغيل-التلقائي-وأول-دخول) |

**حاجات السكربت بيعملها لوحده، وممكن تحتاجك:**

- **الريبو الخاص:** لو ملف `erpnext-main.zip` مش موجود في `Downloads`، السكربت هيقف ويطلب منك تنزّله من المتصفح. نزّله وشغّله تاني.
- **تنزيل frappe و erpnext:** لو الشبكة عندك منعت التنزيل (زي ما حصل قبل كده)، السكربت هيقف ويطبع اللينكات. نزّل الملفين من المتصفح في `Downloads` وشغّله تاني.
- **build:** لو فشل بنقص رام، السكربت بيكمّل للآخر وبيسجّلها. بعد ما تقفل برامج: `cd ~/frappe/frappe-bench && bench build`.
- **الأنيميشن:** لو ملفات القائمة الجانبية مش موجودة في التطبيق، بيكمّل وبينبهك، والموقع بيشتغل عادي.

---

## تنزيل السكربت الصح حسب جهازك

كل جهاز له سكربت واحد، وبيتعمل نفس الشغل. نزّل اللي يخص جهازك بس:

| جهازك | السكربت | الحالة |
| --- | --- | --- |
| ويندوز 10 أو 11 (WSL2) | `install-erpnext-wsl.sh` | مدعوم ومجرب على جهاز حقيقي |
| لينكس: أوبونتو 22.04 أو 24.04 | `install-bench-ubuntu.sh` | مدعوم، ونفس الـ١٤ مرحلة بالظبط |
| ماك | `install-bench-macos.sh` | **غير مدعوم حاليًا**، قديم وفيه hrms و`git clone` |

**مش عارف جهازك؟** لو ويندوز 10 أو 11، خد الأول. لو ويندوز ٧، الـWSL مش موجود عليه، فشوف [لو الجهاز لينكس أو ويندوز ٧](#لو-الجهاز-لينكس-أو-ويندوز-٧-أوبونتو-مباشرة-أو-جوه-فيرتوال) وامشي على سكربت لينكس.

**الخطوات تحت مكتوبة لويندوز.** لو جهازك لينكس، نفس الخطوات بالظبط ما عدا حاجتين: السكربت اسمه `install-bench-ubuntu.sh`، ومفيش `/mnt/c` فنزّله من كروم جوه أوبونتو. التفاصيل في [قسم لينكس](#لو-الجهاز-لينكس-أو-ويندوز-٧-أوبونتو-مباشرة-أو-جوه-فيرتوال).

---

## قبل ما تبدأ

**تبدأ من أنهي محطة؟** جهاز جديد عمره ما اتعمل عليه ERPNext: ابدأ من [المحطة ٢](#المحطة-٢-wsl-وأوبونتو) ومتعملش المحطة ١. جهاز فيه تثبيت قديم: ابدأ من [المحطة ١](#المحطة-١-نضّف-التثبيت-القديم).

| الحاجة | المطلوب | ملاحظة |
| --- | --- | --- |
| ويندوز | 10 إصدار 2004 (Build 19041) أو أحدث، أو ويندوز 11 | 64-bit |
| Virtualization | مفعّل من الـ BIOS | من غيره `wsl --install` بيفشل |
| رام | 8 جيجا الحد الأدنى، 16 مريحة | WSL بياخد 50% من رام الجهاز افتراضيًا |
| مساحة فاضية | 20 جيجا على `C:` | الـ bench لوحده حوالي 2.5 جيجا |
| نت | حوالي 2.5 جيجا تنزيل في التثبيت | أول مرة بس |
| الوقت | من ساعة وربع لساعتين | حسب النت وسرعة الجهاز |

**قبل أي حاجة، خد بالك من تلات حاجات:**

1. **متخليش الـ bench على `/mnt/c`.** قرص ويندوز بطيء جدًا على bench، والبناء ممكن يفشل. كل حاجة بتتحط في `/home/saif`.
2. **اسم يوزر أوبونتو خليه `saif`.** ملف الخدمة في الريبو مكتوب باسم `saif`، ولو غيّرته فيه خطوة صغيرة في الآخر بتظبطه.
3. **سيب شباك أوبونتو مفتوح وإنت شغال.** الأوامر بتتنفّذ جواه، مش في PowerShell.

---

## لو الجهاز لينكس أو ويندوز ٧: أوبونتو مباشرة أو جوه فيرتوال

**على ويندوز ٧ مفيش تثبيت.** WSL مش موجود عليه خلاص، وDocker Desktop كمان مش بيدعمه. مفيش طريق تالت. الحل الوحيد إن الجهاز يبقى لينكس: يا أوبونتو مكان ويندوز، يا أوبونتو جوه فيرتوال بوكس على ويندوز ٧.

| الطريق | إمتى تختاره | ملاحظة |
| --- | --- | --- |
| أوبونتو مكان ويندوز | لو الجهاز مخصص للنظام، أو مفيش حاجة على ويندوز محتاجها | أسرع وأخف، والرام كلها للنظام |
| أوبونتو جوه فيرتوال بوكس | لو ويندوز ٧ لازم يفضل موجود | أبطأ، والفيرتوال بياخد رام من الجهاز |

**الرام:** ٤ جيجا الحد الأدنى و٨ مريحة. الفيرتوال بياخد الرام اللي بتخصصها للجهاز الوهمي من رام الجهاز الأصلية، فلو الجهاز ٤ جيجا وديته ٣، النظام هيبقى بطيء.

**تبدأ من فين:** متعملش المحطة ١ ولا المحطة ٢، دول بيتكلموا عن WSL وويندوز. ابدأ من [المحطة ٣](#المحطة-٣-حزم-أوبونتو-والخدمات) على طول.

**تنزيل السكربت:** السكربت بتاعك هو `install-bench-ubuntu.sh`، مش بتاع ويندوز. نزّله من <https://github.com/saifelsheikh300/erpnext/blob/main/install-bench-ubuntu.sh> (زر التنزيل ⤓)، ونزّل كمان ريبو التطبيق من <https://github.com/saifelsheikh300/erpnext/archive/refs/heads/main.zip>، والاتنين من كروم **جوه أوبونتو**. مسار `/mnt/c` مش موجود، فبعد التنزيل:

```bash
cp ~/Downloads/install-bench-ubuntu.sh ~
```

```bash
bash ~/install-bench-ubuntu.sh
```

السكربت بيدوّر على `erpnext-main.zip` في `~/Downloads` لوحده، فسيبه هناك.

**حاجات بتتغير في المحطات:**

- **المحطة ٢ (WSL):** متعملهاش خالص.
- **المحطة ١٣، خطوة ٥٧ (ملف Startup بتاع ويندوز):** متعملهاش، ملف ده مالوش معنى هنا. خدمة `erpnext` بتقوم لوحدها مع تشغيل أوبونتو، من غير أي حاجة تانية.
- **المحطة ١٤ (لينك الموبايل):** نفس الفكرة، بس نزّل Tailscale جوه أوبونتو، والأوامر بتاخد `sudo`.

**فيرتوال بوكس باختصار:**

1. نزّل VirtualBox من <https://www.virtualbox.org>. لو النسخة الأخيرة مش بتدعم ويندوز ٧، الموقع فيه صفحة النسخ القديمة (Download Old Builds) اللي بتدعمه.
2. نزّل أوبونتو من <https://ubuntu.com/download>، واختار **24.04 LTS**، نفس النسخة اللي الدليل ده مبني عليها.
3. اعمل جهاز وهمي جديد: النوع Linux، والإصدار Ubuntu 64-bit، ورام ٤ جيجا على الأقل (٨ أحسن)، وهارد ٢٥ جيجا.
4. شغّل الجهاز الوهمي، اختار ملف الأوبونتو، وثبّت (امسح القرص الوهمي بالكامل).
5. بعد التثبيت، افتح ترمينال جوه أوبونتو وابدأ من [المحطة ٣](#المحطة-٣-حزم-أوبونتو-والخدمات).
6. عشان تفتح الموقع من متصفح ويندوز ٧: خلّي الشبكة `Bridged` وخد عنوان الجهاز الوهمي من `ip a`، أو خلّيها `NAT` واعمل Port Forwarding للمنفذ 8000 من إعدادات الشبكة.

---

## خريطة الطريق

| المحطة | إيه اللي فيها | الوقت |
| --- | --- | --- |
| ١ | مسح التثبيت القديم من جذوره | 5 دقايق |
| ٢ | تثبيت WSL وأوبونتو | 15 دقيقة + ريستارت |
| ٣ | حزم أوبونتو + MariaDB و Redis و cron | 10 دقايق |
| ٤ | باسوردات + ظبط MariaDB | 5 دقايق |
| ٥ | node 18 و yarn | 5 دقايق |
| ٦ | uv و bench | 3 دقايق |
| ٧ | تنزيل frappe و erpnext كملفات ZIP | 10 دقايق |
| ٨ | bench init | 10 لـ 20 دقيقة |
| ٩ | إنشاء الموقع | 5 دقايق |
| ١٠ | تركيب erpnext | 10 دقايق |
| ١١ | تركيب easyorders_bridge | 5 دقايق |
| ١٢ | migrate و build | 10 دقايق |
| ١٣ | التشغيل التلقائي وأول دخول | 5 دقايق |
| ١٤ | لينك ثابت تفتح بيه النظام من أي جهاز (Tailscale Funnel) | 20 دقيقة |

**جهاز لينكس أو ويندوز ٧؟** متعملش المحطة ١ و٢، ابدأ من المحطة ٣، وشوف [لو الجهاز لينكس أو ويندوز ٧](#لو-الجهاز-لينكس-أو-ويندوز-٧-أوبونتو-مباشرة-أو-جوه-فيرتوال).

---

## المحطة ١: نضّف التثبيت القديم

الطريق الآمن والوحيد اللي بيمسح كل حاجة فعلًا هو مسح توزيعة أوبونتو كلها من WSL وإعادة تنزيلها. ده بيمسح الـ bench وقاعدة البيانات والخدمة والمستخدمين، ومفيش حاجة قديمة بتفضل تعطّل التثبيت الجديد.

> **تحذير:** الأمر ده بيمسح **كل** حاجة جوه أوبونتو، مش ERPNext بس. لو عندك ملفات تانية جوه أوبونتو عايز تحتفظ بيها، خدها الأول على ويندوز، أو استخدم الطريق البديل في آخر المحطة.

### خطوة ١: شوف اسم التوزيعة عندك

في PowerShell **كمسؤول**:

```powershell
wsl -l -v
```

**تأكد:** هتشوف جدول فيه اسم التوزيعة (غالبًا `Ubuntu-24.04` أو `Ubuntu`). خد الاسم ده زي ما هو مكتوب بالحرف.

### خطوة ٢: امسح التوزيعة

```powershell
wsl --unregister Ubuntu-24.04
```

**تأكد:** `wsl -l -v` مبقاش فيه أوبونتو خالص.

> لو ظهرت رسالة إن الاسم مش موجود، يبقى اسم توزيعتك مختلف. اكتب الاسم اللي ظهر في خطوة ١ مكان `Ubuntu-24.04`.

بعد كده روح على [المحطة ٢](#المحطة-٢-wsl-وأوبونتو) على طول.

### الطريق البديل: تمسح ERPNext بس وتسيب أوبونتو

لو مش عايز تمسح أوبونتو، نفّذ الستة أوامر دي بالترتيب جوه شباك أوبونتو. الأمر الأول بيوقف الخدمة، والتاني بيوقف قاعدة البيانات، والتالت بيمسح الـ bench، والرابع بيوريك قواعد البيانات، والخامس بيمسح قاعدة بيانات الموقع، والسادس بيرجّع مستخدم root لحالته الأصلية.

```bash
sudo systemctl disable --now erpnext
```

```bash
sudo systemctl stop mariadb redis-server
```

```bash
rm -rf ~/frappe ~/src ~/hrms-off
```

```bash
sudo mariadb -e "SHOW DATABASES;"
```

```bash
sudo mariadb -e "DROP DATABASE \`_1bd3e0294da19198\`;"
```

```bash
sudo mariadb -e "ALTER USER 'root'@'localhost' IDENTIFIED VIA unix_socket; FLUSH PRIVILEGES;"
```

**تأكد:** في خطوة `SHOW DATABASES` هتشوف قاعدة اسمها شبه `_1bd3e0294da19198`. انسخ الاسم بالحرف من عندك وحطه في أمر `DROP DATABASE` بين علامتين backtick. لو الأمر التاني (`systemctl disable`) قال إن الخدمة مش موجودة، عادي، كمّل.

---

## المحطة ٢: WSL وأوبونتو

### خطوة ٣: ثبّت WSL وأوبونتو

في PowerShell **كمسؤول**:

```powershell
wsl --install -d Ubuntu-24.04
```

**تأكد:** هتلاقي رسالة إن التنزيل بدأ، وفي الآخر بيطلب منك ريستارت.

### خطوة ٤: اعمل ريستارت للجهاز

**تأكد:** بعد ما الجهاز يقوم، `wsl -l -v` في PowerShell بيوريك `Ubuntu-24.04` وجنبها `2` في خانة VERSION.

### خطوة ٥: افتح Ubuntu من قائمة ابدأ

أول مرة هيسألك على **اسم مستخدم** و**باسورد** لأوبونتو. الاسم خليه `saif`. الباسورد مش بيظهر وإنت بتكتبه، وده طبيعي.

**تأكد:** السطر بقى شكله `saif@DESKTOP-XXXX:~$`. ده الشباك اللي هتشتغل فيه لكل الخطوات الجاية.

### خطوة ٦: اتأكد إن systemd شغال

```bash
ps -p 1 -o comm=
```

**تأكد:** لازم يطبع `systemd`. لو طبع `init`، شوف قسم المشاكل تحت، لأن التشغيل التلقائي في المحطة ١٣ بيعتمد عليه.

### خطوة ٧ (اختياري، لو الرام 8 جيجا): وسّع رام أوبونتو

في PowerShell:

```powershell
notepad $env:USERPROFILE\.wslconfig
```

اكتب فيه السطرين دول واحفظ:

```ini
[wsl2]
memory=6GB
```

وبعدين في PowerShell:

```powershell
wsl --shutdown
```

وافتح Ubuntu تاني من قائمة ابدأ.

**تأكد:** جوه أوبونتو `free -g` هيوريك حوالي 6 جيجا في خانة total.

### لو حصلت مشكلة (المحطة ٢)

| المشكلة | السبب | الحل |
| --- | --- | --- |
| `wsl` بيقول command not found | WSL مش متثبت أو ويندوز قديم | `wsl --update` وبعدها كرر أمر التثبيت |
| التنزيل واقف عند 0% | تحميل التوزيعة من Microsoft Store | `wsl --install --web-download -d Ubuntu-24.04` |
| `ps -p 1 -o comm=` طبع `init` | systemd مقفول | `sudo tee /etc/wsl.conf` بالمحتوى `[boot]` و`systemd=true`، وبعدها `wsl --shutdown` من PowerShell وافتح تاني |
| مش لاقي نت جوه أوبونتو | WSL علّق شبكته | `wsl --shutdown` من PowerShell، وبعدها افتح Ubuntu تاني |
| نسيت باسورد أوبونتو | مفيش | `wsl -d Ubuntu-24.04 -u root passwd saif` من PowerShell |

---

## المحطة ٣: حزم أوبونتو والخدمات

### خطوة ٨: حدّث قائمة الحزم

```bash
sudo apt-get update
```

**تأكد:** آخر سطر فيه `Reading package lists... Done` من غير أخطاء.

### خطوة ٩: ثبّت الحزم

```bash
sudo apt-get install -y git curl ca-certificates build-essential pkg-config python3-dev libffi-dev mariadb-server mariadb-client libmariadb-dev redis-server cron
```

**تأكد:** آخر سطر فيه `Setting up` لآخر حزمة، ومفيش `E:` في الآخر.

> `build-essential` و`pkg-config` و`python3-dev` مش رفاهية: من غيرهم `bench init` بيفشل بـ `Python.h: No such file` في مكتبة hiredis.

### خطوة ١٠: ثبّت wkhtmltopdf للطباعة

```bash
sudo apt-get install -y wkhtmltopdf libxrender1 libxext6 fontconfig
```

**تأكد:** `wkhtmltopdf --version` بيطبع رقم إصدار. لو الحزمة مش متاحة في نسختك، سيبها وكمّل، بس الطباعة PDF مش هتشتغل.

### خطوة ١١: شغّل الخدمات وخليها تقوم مع كل تشغيل

```bash
sudo systemctl enable --now mariadb redis-server cron
```

**تأكد:** `systemctl is-active mariadb redis-server cron` بيطبع تلات سطور، كلها `active`.

### خطوة ١٢: اتأكد إن Redis بيرد

```bash
redis-cli ping
```

**تأكد:** بيرد `PONG`.

### لو حصلت مشكلة (المحطة ٣)

| المشكلة | السبب | الحل |
| --- | --- | --- |
| `Could not get lock /var/lib/dpkg/lock` | عملية apt تانية شغالة | استنى دقيقة وكرر الأمر |
| `Temporary failure resolving` | DNS في WSL | `wsl --shutdown` من PowerShell، وافتح Ubuntu تاني |
| `redis-cli ping` بيرد Connection refused | الخدمة مش شغالة | `sudo systemctl restart redis-server` |
| `mariadb` مش `active` | أول تشغيل بيعمل تهيئة | `sudo systemctl restart mariadb` وبعدها `systemctl is-active mariadb` |

---

## المحطة ٤: الباسوردات و MariaDB

باسوردين بس: واحد لـ root بتاع قاعدة البيانات، وواحد لدخول ERPNext باسم Administrator. هنولّدهم ونحفظهم في ملف، عشان مفيش باسورد ثابت في الدليل ومفيش كتابة يدوية تتحوّل لغلطة.

### خطوة ١٣: ولّد الباسوردين واحفظهم

```bash
printf 'DBPASS=%s\nADMINPASS=%s\n' "$(head -c12 /dev/urandom | base64 | tr -dc 'A-Za-z0-9')" "$(head -c9 /dev/urandom | base64 | tr -dc 'A-Za-z0-9')" > ~/erpnext-passwords.txt
```

**تأكد:** الملف موجود: `ls -l ~/erpnext-passwords.txt`.

### خطوة ١٤: اقرأ الباسوردين واحفظهم في مكان آمن

```bash
cat ~/erpnext-passwords.txt
```

**تأكد:** هتشوف سطرين: `DBPASS=` و`ADMINPASS=`. الباسورد بتاع `ADMINPASS` هو اللي هتدخل بيه على ERPNext، فخده في الملاحظات أو في مدير الباسوردات.

### خطوة ١٥: حمّل الباسوردين في الشباك الحالي

```bash
source ~/erpnext-passwords.txt
```

**تأكد:** `echo $ADMINPASS` بيطبع الباسورد.

> كل شباك أوبونتو جديد تفتحه، ابدأ بسطر `source ~/erpnext-passwords.txt` قبل أي أمر فيه `$DBPASS` أو `$ADMINPASS`. من غير السطر ده الأوامر هتاخد باسورد فاضي.

### خطوة ١٦: ظبط root بتاع MariaDB

```bash
sudo mariadb -e "DELETE FROM mysql.user WHERE User=''; ALTER USER 'root'@'localhost' IDENTIFIED VIA mysql_native_password USING PASSWORD('$DBPASS'); FLUSH PRIVILEGES;"
```

**تأكد:** الأمر بيرجع من غير أي رسالة. ده معناه إنه نجح.

### خطوة ١٧: اتأكد إنك بتدخل بباسورد root

```bash
mariadb -u root -p"$DBPASS" -e "SELECT 1"
```

**تأكد:** بيطبع جدول صغير فيه `1`.

### لو حصلت مشكلة (المحطة ٤)

| المشكلة | السبب | الحل |
| --- | --- | --- |
| `Access denied for user 'root'@'localhost'` في خطوة ١٦ | root عنده باسورد قديم من التثبيت اللي فات | الطريق اللي تحت: تصفير باسورد root |
| `SELECT 1` بيرجع Access denied | الباسورد مش مطابق | `source ~/erpnext-passwords.txt` وبعدها كرر خطوة ١٦ |
| `ERROR 1175 safe update mode` | MariaDB بيمنع DELETE من غير مفتاح | `SET SQL_SAFE_UPDATES=0;` قبل الـ DELETE في نفس الأمر |

**تصفير باسورد root** (لو خطوة ١٦ نفسها رفضت تدخل): وقّف الخدمة، شغّل MariaDB من غير فحص الباسورد، امسح الباسورد القديم، وقّفها، شغّلها تاني، وبعدها كرر خطوة ١٦.

```bash
sudo systemctl stop mariadb
```

```bash
sudo mysqld_safe --skip-grant-tables --skip-networking &
```

```bash
sleep 5; sudo mariadb -e "FLUSH PRIVILEGES; ALTER USER 'root'@'localhost' IDENTIFIED VIA unix_socket;"
```

```bash
sudo pkill mysqld_safe; sudo pkill mariadbd; sleep 3
```

```bash
sudo systemctl start mariadb
```

**تأكد:** `sudo mariadb -e "SELECT 1"` بيدخل من غير باسورد. بعدها ارجع لخطوة ١٦.

---

## المحطة ٥: node و yarn

ERPNext v15 بيبني واجهته بـ node، وbench بيحتاج node 18 بالتحديد.

### خطوة ١٨: نزّل nvm

```bash
curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh | bash
```

**تأكد:** آخر سطر فيه `=> Close and reopen your terminal to start using nvm`.

### خطوة ١٩: حمّل nvm في الشباك الحالي

```bash
source ~/.nvm/nvm.sh
```

**تأكد:** `nvm --version` بيطبع رقم زي `0.40.3`.

### خطوة ٢٠: ثبّت node 18

```bash
nvm install 18
```

**تأكد:** `node -v` بيطبع `v18.` في الأول.

### خطوة ٢١: ثبّت yarn

```bash
npm install -g yarn
```

**تأكد:** `yarn --version` بيطبع `1.22.` في الأول.

### لو حصلت مشكلة (المحطة ٥)

| المشكلة | السبب | الحل |
| --- | --- | --- |
| `nvm: command not found` | الشباك فتح قبل التثبيت | `source ~/.nvm/nvm.sh` |
| `node -v` بيرجع رقم 10 أو 12 | node النظام القديم هو اللي شغال | `nvm use 18` وبعدها `node -v` |
| `yarn: command not found` | npm ثبّت في مسار مش في PATH | `source ~/.nvm/nvm.sh` وبعدها `npm install -g yarn` |

---

## المحطة ٦: uv و bench

### خطوة ٢٢: ثبّت uv

```bash
curl -LsSf https://astral.sh/uv/install.sh | sh
```

**تأكد:** آخر سطر فيه `installed to` ومسار فيه `.local/bin`.

### خطوة ٢٣: خلّي `~/.local/bin` في PATH لكل شباك جديد

```bash
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc && source ~/.bashrc
```

**تأكد:** `echo $PATH` فيه `/home/saif/.local/bin`.

### خطوة ٢٤: ثبّت bench

```bash
uv tool install frappe-bench
```

**تأكد:** `bench --version` بيطبع رقم زي `5.32.0`.

### خطوة ٢٥: عرّف git باسمك

```bash
git config --global user.name saif && git config --global user.email saif@localhost
```

**تأكد:** `git config --global user.name` بيطبع `saif`.

> السطر ده مش شكليات: من غيره كل `git commit` في الخطوات الجاية بيفشل برسالة `Author identity unknown`، والـ bench مش هيقدر يجهّز الكود.

### لو حصلت مشكلة (المحطة ٦)

| المشكلة | السبب | الحل |
| --- | --- | --- |
| `bench: command not found` | PATH لسه مش متحدّث في الشباك ده | `source ~/.bashrc` |
| `uv: command not found` | نفس السبب | `source ~/.bashrc` وبعدها كرر خطوة ٢٤ |
| `uv tool install` فشل في النص | تحميل مقطوع | كرر خطوة ٢٤، هي كمّل من مكانه |

---

## المحطة ٧: نزّل frappe و erpnext

على الشبكة بتاعتك `git clone` من GitHub فشل أربع مرات بأخطاء مختلفة (`curl 92`، `curl 18`، `early EOF`)، وكل محاولات الإصلاح (HTTP/1.1، MTU، إيقاف IPv6) ما نفعتش. اللي نجح فعلًا: تنزيل ZIP من المتصفح. عشان كده الدليل ده بيستخدم الـZIP من الأول، مش كخطة بديلة.

الطريقة: تفتح لينك، الملف بينزل في `Downloads` على ويندوز، وبعدها أمر واحد جوه أوبونتو بيفكّه.

### خطوة ٢٦: اعمل مجلد المصادر

```bash
mkdir -p ~/src
```

**تأكد:** `ls ~/src` بيرجع من غير أخطاء.

### خطوة ٢٧: نزّل frappe (فرع version-15)

افتح اللينك ده في كروم على ويندوز:

<https://github.com/frappe/frappe/archive/refs/heads/version-15.zip>

**تأكد:** ملف اسمه `frappe-version-15.zip` موجود في `Downloads`.

### خطوة ٢٨: فكّ frappe جوه أوبونتو

```bash
python3 -m zipfile -e "/mnt/c/Users/kanare/Downloads/frappe-version-15.zip" ~/src
```

**تأكد:** `ls ~/src` فيه مجلد اسمه `frappe-version-15`.

### خطوة ٢٩: غيّر اسم مجلد frappe

```bash
mv ~/src/frappe-version-15 ~/src/frappe
```

**تأكد:** `ls ~/src` فيه `frappe`.

### خطوة ٣٠: حوّل frappe لمستودع git على فرع version-15

```bash
cd ~/src/frappe && git init -q && git add -A && git commit -qm "frappe version-15" && git branch -M version-15
```

**تأكد:** `git branch --show-current` بيطبع `version-15`.

### خطوة ٣١: نزّل erpnext (فرع version-15)

افتح اللينك ده في كروم:

<https://github.com/frappe/erpnext/archive/refs/heads/version-15.zip>

**تأكد:** ملف `erpnext-version-15.zip` في `Downloads`.

### خطوة ٣٢: فكّ erpnext جوه أوبونتو

```bash
python3 -m zipfile -e "/mnt/c/Users/kanare/Downloads/erpnext-version-15.zip" ~/src
```

**تأكد:** `ls ~/src` فيه مجلد `erpnext-version-15`.

### خطوة ٣٣: غيّر اسم مجلد erpnext

```bash
mv ~/src/erpnext-version-15 ~/src/erpnext
```

**تأكد:** `ls ~/src` فيه `frappe` و`erpnext`.

### خطوة ٣٤: حوّل erpnext لمستودع git على فرع version-15

```bash
cd ~/src/erpnext && git init -q && git add -A && git commit -qm "erpnext version-15" && git branch -M version-15
```

**تأكد:** `git branch --show-current` بيطبع `version-15`.

### لو حصلت مشكلة (المحطة ٧)

| المشكلة | السبب | الحل |
| --- | --- | --- |
| الـZIP بينزل باسم مختلف (`frappe-develop.zip`) | اللينك فتح على الفرع الافتراضي | استخدم اللينك المكتوب فوق بالحرف، هو مثبّت على `version-15` |
| `zipfile.BadZipFile` أو الملف ناقص | التنزيل اتقطع | امسح الملف من `Downloads` ونزّله تاني |
| `No such file or directory` في أمر `zipfile` | اسم يوزر ويندوز مش `kanare` | `ls /mnt/c/Users` وشوف اسمك، وحطه في الأمر مكان `kanare` |
| `Author identity unknown` في خطوة ٣٠ أو ٣٤ | git مش متعرّف | ارجع لخطوة ٢٥ |

---

## المحطة ٨: bench init

### خطوة ٣٥: اعمل مجلد frappe

```bash
mkdir -p ~/frappe
```

**تأكد:** `ls ~/frappe` بيرجع من غير أخطاء.

### خطوة ٣٦: ابدأ الـ bench من المصدر اللي نزّلته

```bash
cd ~/frappe && bench init --frappe-path ~/src/frappe --frappe-branch version-15 frappe-bench
```

الخطوة دي أطول خطوة في الدليل، من ١٠ لـ ٢٠ دقيقة، وبتنزّل مكاتب python وnode وتبني الواجهة.

**تأكد:** آخر سطر فيه `Bench frappe already initialized` أو `SUCCESS`, و`ls ~/frappe/frappe-bench` فيه `apps` و`sites` و`env` و`Procfile`.

### لو حصلت مشكلة (المحطة ٨)

| المشكلة | السبب | الحل |
| --- | --- | --- |
| `Python.h: No such file` | مكتبات البناء ناقصة | `sudo apt-get install -y python3-dev build-essential pkg-config` وبعدها كرر خطوة ٣٦ |
| `fatal: could not read Username for 'https://github.com'` | bench بيحاول يعمل clone من النت | اتأكد إن `--frappe-path ~/src/frappe` مكتوب في الأمر، وإن مجلد `~/src/frappe/.git` موجود |
| `command not found: bench` | PATH | `source ~/.bashrc` وبعدها كرر خطوة ٣٦ |
| وقف في النص وقعد ساكت | تنزيل مكاتب بطيء | استنى ١٠ دقايق، لو لسه ساكت اضغط `Ctrl+C` وكرر خطوة ٣٦ بعد ما تمسح `~/frappe/frappe-bench` |
| `frappe-bench already exists` | الخطوة اتعملت قبل كده | متعملهاش تاني، روح على المحطة ٩ |

---

## المحطة ٩: اعمل الموقع

### خطوة ٣٧: اتأكد إن الباسوردين محمّلين

```bash
source ~/erpnext-passwords.txt && echo $ADMINPASS
```

**تأكد:** بيطبع الباسورد بتاع Administrator.

### خطوة ٣٨: اعمل الموقع

```bash
cd ~/frappe/frappe-bench && bench new-site site1.local --db-root-password "$DBPASS" --admin-password "$ADMINPASS" --set-default
```

**تأكد:** آخر سطر فيه `Site site1.local created` أو `Installing frappe...` وبعده `Success`.

### خطوة ٣٩: اتأكد من تطبيقات الموقع

```bash
cd ~/frappe/frappe-bench && bench --site site1.local list-apps
```

**تأكد:** القائمة فيها `frappe` بس في المرحلة دي.

### لو حصلت مشكلة (المحطة ٩)

| المشكلة | السبب | الحل |
| --- | --- | --- |
| `Access denied for user 'root'@'localhost'` | باسورد MariaDB مش مطابق | ارجع لخطوة ١٦، وبعدها `source ~/erpnext-passwords.txt` وكرر خطوة ٣٨ |
| `Database already exists` | الموقع اتعمل قبل كده | `bench --site site1.local list-apps` لو رجّع قائمة، يبقى الموقع موجود، روح المحطة ١٠ |
| `Can't connect to local server through socket` | MariaDB واقف | `sudo systemctl start mariadb` وبعدها كرر خطوة ٣٨ |

---

## المحطة ١٠: ركّب erpnext

### خطوة ٤٠: ضيف erpnext للـ bench

```bash
cd ~/frappe/frappe-bench && bench get-app --branch version-15 ~/src/erpnext
```

**تأكد:** آخر سطر فيه `Successfully installed erpnext` أو `erpnext` في قائمة `apps`.

### خطوة ٤١: ركّب erpnext على الموقع

```bash
cd ~/frappe/frappe-bench && bench --site site1.local install-app erpnext
```

**تأكد:** آخر سطر فيه `Updating Dashboard for erpnext` أو `Success`.

### خطوة ٤٢: اتأكد من التطبيقات

```bash
cd ~/frappe/frappe-bench && bench --site site1.local list-apps
```

**تأكد:** القائمة فيها `frappe` و`erpnext`.

### لو حصلت مشكلة (المحطة ١٠)

| المشكلة | السبب | الحل |
| --- | --- | --- |
| `App erpnext already installed` | اتركب قبل كده | كمّل على المحطة ١١ |
| `Module import failed for Expense Claim Type` | دي بتحصل مع hrms، مش erpnext | متعملش hrms خالص، شوف قسم [HRMS](#hrms-متعملهاش-دلوقتي) |
| `get-app` واقف على clone | نفس مشكلة الشبكة | اتأكد إن المسار `~/src/erpnext` هو اللي في الأمر، مش لينك GitHub |
| `No module named 'erpnext'` بعد التركيب | مكتبة التطبيق مش متثبتة في env | `cd ~/frappe/frappe-bench && uv pip install -e apps/erpnext --python env/bin/python` |

---

## المحطة ١١: ركّب easyorders_bridge

التطبيق بتاعنا موجود جوه نفس الريبو ده، تحت `customizations/apps/easyorders_bridge`. بننزّل الريبو كـZIP من المتصفح، بنفكّه، وبنحط مجلد التطبيق جوه `apps/`. مفيش `git clone` ومفيش توكن.

### خطوة ٤٣: نزّل ريبو التطبيق

افتح اللينك ده في كروم (وإنت داخل بحسابك على GitHub):

<https://github.com/saifelsheikh300/erpnext/archive/refs/heads/main.zip>

**تأكد:** ملف `erpnext-main.zip` في `Downloads`.

### خطوة ٤٤: فكّ الريبو جوه أوبونتو

```bash
python3 -m zipfile -e "/mnt/c/Users/kanare/Downloads/erpnext-main.zip" ~/src
```

**تأكد:** `ls ~/src` فيه مجلد `erpnext-main`.

### خطوة ٤٥: انسخ التطبيق جوه الـ bench

```bash
cp -r ~/src/erpnext-main/customizations/apps/easyorders_bridge ~/frappe/frappe-bench/apps/
```

**تأكد:** `ls ~/frappe/frappe-bench/apps` فيه `easyorders_bridge`.

### خطوة ٤٦: ثبّت مكاتب التطبيق

```bash
cd ~/frappe/frappe-bench && uv pip install -e apps/easyorders_bridge --python env/bin/python
```

**تأكد:** آخر سطر فيه `Installed` أو `Successfully installed easyorders-bridge`.

### خطوة ٤٧: ضيف التطبيق لقائمة الـ bench

```bash
echo easyorders_bridge >> ~/frappe/frappe-bench/sites/apps.txt
```

**تأكد:** `cat ~/frappe/frappe-bench/sites/apps.txt` فيه سطر `easyorders_bridge`.

### خطوة ٤٨: ركّب التطبيق على الموقع

```bash
cd ~/frappe/frappe-bench && bench --site site1.local install-app easyorders_bridge
```

**تأكد:** آخر سطر فيه `Success` أو `Installing easyorders_bridge`.

### خطوة ٤٩: فحص التطبيق

```bash
cd ~/frappe/frappe-bench && bench --site site1.local execute easyorders_bridge.api.check_install
```

**تأكد:** بيرجع بيانات فيها أسماء التطبيقات والدوك تايبس: `EasyOrders Settings` و`EasyOrders Order` و`EasyOrders Item Map` و`EasyOrders Log`.

### لو حصلت مشكلة (المحطة ١١)

| المشكلة | السبب | الحل |
| --- | --- | --- |
| `No such file or directory` في خطوة ٤٥ | الـZIP فُكّ في مكان تاني | `ls ~/src` وشوف اسم المجلد بالظبط |
| `error: package directory ... does not exist` | نسخت مجلد غلط | اتأكد إن جوه `apps/easyorders_bridge` فيه `pyproject.toml` |
| `install-app` بيقول `App easyorders_bridge not found` | السطر مش في `apps.txt` | كرر خطوة ٤٧ |
| `check_install` بيرجع خطأ | التطبيق مركّب بس الدوك تايبس مش متعملة | `cd ~/frappe/frappe-bench && bench --site site1.local migrate` |

---

## المحطة ١٢: migrate و build

### خطوة ٥٠: طبّق التغييرات على قاعدة البيانات

```bash
cd ~/frappe/frappe-bench && bench --site site1.local migrate
```

**تأكد:** آخر سطر فيه `Updating DocTypes` وبعده `Success`.

### خطوة ٥١: ابني الواجهة

```bash
cd ~/frappe/frappe-bench && bench build
```

**تأكد:** آخر سطر فيه `DONE` و`Total Build Time`. لو فشل بنقص ذاكرة، شوف الجدول تحت.

### خطوة ٥٢: نضّف الكاش وشغّل المهام المجدولة

```bash
cd ~/frappe/frappe-bench && bench --site site1.local clear-cache && bench --site site1.local enable-scheduler
```

**تأكد:** الأمرين بيرجعوا من غير أخطاء.

### لو حصلت مشكلة (المحطة ١٢)

| المشكلة | السبب | الحل |
| --- | --- | --- |
| `bench build` اتقتل بنقص ذاكرة | الرام المتاحة لأوبونتو قليلة | اقفل البرامج التانية، واعمل خطوة ٧ بـ `memory=6GB`، وبعدها كرر خطوة ٥١ |
| `ModuleNotFoundError: No module named 'hrms'` | جرّبت hrms قبل كده وفشل | شوف قسم [HRMS](#hrms-متعملهاش-دلوقتي) |
| `bench build` بياخد وقت طويل | طبيعي أول مرة | استنى ١٠ دقايق |
| migrate بيفشل على دوك تايب | نسخة قاعدة البيانات قديمة | `bench --site site1.local migrate --skip-search-index` وكرر |

---

## المحطة ١٣: التشغيل التلقائي وأول دخول

`bench start` لوحده بيقف أول ما تقفل الشباك، لأن honcho بياخد إشارة إغلاق وبيقفل السيرفر معاه. الحل اللي نجح فعلًا على الجهاز: خدمة systemd اسمها `erpnext`، بتحافظ على السيرفر شغال، وبتقوم لوحدها كل ما أوبونتو يشتغل.

### خطوة ٥٣: انسخ ملف الخدمة

```bash
sudo cp ~/src/erpnext-main/install/erpnext.service /etc/systemd/system/erpnext.service
```

**تأكد:** `cat /etc/systemd/system/erpnext.service` بيطبع محتوى الملف.

### خطوة ٥٤: حدّث systemd بالملف الجديد

```bash
sudo systemctl daemon-reload
```

**تأكد:** الأمر بيرجع من غير أي رسالة.

### خطوة ٥٥: فعّل الخدمة وشغّلها

```bash
sudo systemctl enable --now erpnext
```

**تأكد:** `systemctl is-active erpnext` بيطبع `active`.

### خطوة ٥٦: اتأكد إن الموقع بيرد

```bash
sleep 20; curl -I http://localhost:8000
```

**تأكد:** أول سطر فيه `HTTP/1.1 200` أو `HTTP/1.1 302`. لو `000`، استنى ٣٠ ثانية وجرب تاني، أول تشغيل بيعمل تهيئة.

### خطوة ٥٧: خلّي أوبونتو تقوم لوحدها مع ويندوز

الملف ده بيفتح WSL من غير شباك ظاهر، وsystemd بعدها بيقوم الخدمة لوحده. انسخه في مجلد Startup:

```bash
cp ~/src/erpnext-main/install/start-erpnext-on-logon.vbs "/mnt/c/Users/kanare/AppData/Roaming/Microsoft/Windows/Start Menu/Programs/Startup/"
```

**تأكد:** `ls "/mnt/c/Users/kanare/AppData/Roaming/Microsoft/Windows/Start Menu/Programs/Startup/"` فيه `start-erpnext-on-logon.vbs`.

### خطوة ٥٨: اعمل ريستارت للجهاز وجرّب من غير أي أمر

بعد الريستارت، استنى دقيقتين، وافتح من متصفح ويندوز:

<http://localhost:8000>

**تأكد:** صفحة تسجيل الدخول بتظهر لوحدها من غير ما تفتح أوبونتو ولا تكتب أي أمر.

### خطوة ٥٩: ادخل أول مرة

- المستخدم: `Administrator`
- الباسورد: قيمة `ADMINPASS` من `~/erpnext-passwords.txt`

**تأكد:** وصلت لشاشة إعداد الشركة (الاسم، العملة EGP، الدولة).

### خطوة ٦٠: كمّل إعداد الشركة

الاسم والعملة `EGP` والدولة، واحفظ.

**تأكد:** القائمة الجانبية ظهرت، وفيها `EasyOrders` و`Employees` و`Items`.

### لو حصلت مشكلة (المحطة ١٣)

| المشكلة | السبب | الحل |
| --- | --- | --- |
| `systemctl is-active erpnext` بيرجع `failed` | الخدمة وقعت | `sudo journalctl -u erpnext -n 30 --no-pager` وشوف آخر ٣٠ سطر |
| `Failed to determine user 'saif'` | اسم يوزر أوبونتو مختلف | `sudo sed -i "s|/home/saif|$HOME|g; s|^User=saif|User=$USER|" /etc/systemd/system/erpnext.service && sudo systemctl daemon-reload && sudo systemctl restart erpnext` |
| `bench: command not found` في لوج الخدمة | PATH مش موجود في بيئة الخدمة | `sudo sed -i "s|ExecStart=.*|ExecStart=/bin/bash -lc \"$HOME/.local/bin/bench start\"|" /etc/systemd/system/erpnext.service && sudo systemctl daemon-reload && sudo systemctl restart erpnext` |
| الصفحة مش بتفتح على 8000 بعد الريستارت | WSL مقفولة | افتح Ubuntu من قائمة ابدأ مرة، وبعدها `systemctl is-active erpnext` |
| الصفحة بترجع 502 أو بتحمّل للأبد | السيرفر لسه بيقوم | استنى دقيقة، وبعدها `sudo systemctl restart erpnext` |
| الباسورد مش مقبول في الدخول | نسخت باسورد الداتابيز بدل باسورد الأدمن | `cat ~/erpnext-passwords.txt` وخد `ADMINPASS` |

---

## المحطة ١٤: لينك ثابت تفتح بيه النظام من أي جهاز

المطلوب: لينك ثابت، أول ما الجهاز يتفتح، تفتحه من أي متصفح على أي جهاز، تدخل اليوزر والباسورد وتشتغل. من غير ما تنزّل برنامج على الأجهزة التانية.

الحل: **Tailscale Funnel**. Tailscale بيعمل شبكة خاصة بين أجهزتك، وFunnel بيطلّع منها لينك https ثابت متاح للعالم كله، وبيوصّله للمنفذ 8000 اللي جوه أوبونتو. اللي بيفتح اللينك مش محتاج Tailscale ولا أي برنامج تاني، بيفتحه من المتصفح على طول.

**إزاي المسار بيشتغل:** Funnel شغال على ويندوز، وبياخد الطلبات ويوديها لـ`localhost:8000` على ويندوز، وويندوز بيوصّلها لأوبونتو اللي جوه WSL، وده سلوك WSL2 الافتراضي. و`bench serve` بيقرا اسم الموقع من `sites/currentsite.txt` مش من الدومين اللي جاي في الطلب، فاسم اللينك مش هيكسر الموقع.

**شكل اللينك:** `https://<اسم-جهازك>.<اسم-شبكتك>.ts.net`

### خطوة ٦١: نزّل Tailscale على ويندوز

افتح اللينك ده في كروم على ويندوز: <https://tailscale.com/download/windows>

ثبّته، وبعد التثبيت سجّل دخول (بحساب جوجل أو مايكروسوفت أو إيميل).

**تأكد:** أيقونة Tailscale في شريط المهام، ولما تضغط عليها مكتوب `Connected`.

### خطوة ٦٢: شوف اسم جهازك

في PowerShell:

```powershell
tailscale status
```

**تأكد:** أول سطر فيه اسم جهازك وجنبه `windows`. الاسم ده هو اللي هيبقى في اللينك.

### خطوة ٦٣: شغّل الـFunnel أول مرة

في PowerShell **كمسؤول**:

```powershell
tailscale funnel 8000
```

أول مرة هيفتح صفحة موافقة على تفعيل Funnel، وافق عليها، وبعدها هيرجع للشباك ويطبع اللينك.

**تأكد:** ظهر سطر `Available on the internet:` وتحته لينك بيبدأ بـ`https://` وينتهي بـ`.ts.net`.

### خطوة ٦٤: خلي الـFunnel شغال في الخلفية

دوس `Ctrl+C` في نفس الشباك، وبعدها:

```powershell
tailscale funnel --bg 8000
```

**تأكد:** `tailscale funnel status` بيوريك اللينك، وتحته سطر فيه `/ proxy http://127.0.0.1:8000`.

### خطوة ٦٥: جرّب من موبايل على شبكة تانية

على الموبايل، **اقفل الواي فاي** وخليه على بيانات الموبايل، عشان تتأكد إنه شغال من بره البيت فعلًا، وافتح اللينك في المتصفح.

**تأكد:** صفحة تسجيل دخول ERPNext ظهرت.

> أول مرة ممكن تاخد دقيقة أو دقيقتين لحد ما اسم اللينك ينتشر على DNS. لو مش فاتح، استنى ١٠ دقايق وجرّب تاني.

### خطوة ٦٦: ادخل من الموبايل

المستخدم `Administrator`، والباسورد اللي حفظته في المحطة ٤.

**تأكد:** القائمة الجانبية ظهرت على الموبايل.

### خطوة ٦٧: غيّر باسورد Administrator

دلوقتي الباب مفتوح على الإنترنت، فالباسورد هو الحماية الوحيدة. من المتصفح، افتح لينك النظام بتاعك وضيف في آخره `/update-password`، وغيّر الباسورد لباسورد طويل (١٦ حرف على الأقل) واحفظه في مدير باسوردات.

**تأكد:** خرجت من النظام ودخلت تاني بالباسورد الجديد.

### خطوة ٦٨: اقفل محاولات الدخول الفاشلة

في ERPNext افتح `/app/system-settings`، ودوّر على `Allow Consecutive Login Attempts` وخليها `5`، و`Allow Login After Fail` خليها `300`.

**تأكد:** حفظت، والقيم ظاهرة زي ما حطيتهم.

> الإعداد ده شغال افتراضيًا على ١٠ محاولات وقفل ٦٠ ثانية، والخطوة دي بتشدّه. يعني أي حد بيجرّب باسوردات هيتقفل حسابه بعد ٥ محاولات لمدة ٥ دقايق.

### خطوة ٦٩: اعمل ريستارت واتأكد إن اللينك رجع لوحده

اقفل الجهاز وافتحه، واستنى ٣ دقايق من غير ما تفتح أي حاجة، وبعدها افتح اللينك من الموبايل على البيانات.

**تأكد:** صفحة الدخول ظهرت من غير ما تلمس الكمبيوتر.

### لو حصلت مشكلة (المحطة ١٤)

| المشكلة | السبب | الحل |
| --- | --- | --- |
| اللينك مش بيفتح من بره | Funnel واقف أو الكمبيوتر مقفول | `tailscale funnel status` على ويندوز، لو مفيش لينك أعد خطوة ٦٤ |
| `funnel` بيقول `Funnel is not enabled` | Funnel مش متفعّل في الشبكة | من لوحة Tailscale: `Access controls`، وبعدها `Add Funnel to policy`، وبعدها أعد خطوة ٦٣ |
| `HTTPS is disabled` | شهادات HTTPS مقفولة | من لوحة Tailscale: `DNS`، وفعّل `HTTPS Certificates`، وأعد خطوة ٦٣ |
| اللينك بيفتح 404 أو `Site does not exist` | الموقع الافتراضي مش متظبط | جوه أوبونتو: `cd ~/frappe/frappe-bench && bench use site1.local`، وبعدها `sudo systemctl restart erpnext` |
| اللينك بيفتح بس ببطء شديد | Funnel لسه beta وفيه حدود سرعة | طبيعي، لو مزعج استخدم البديل الأضيق تحت |
| بعد ريستارت اللينك وقف | إعداد الـFunnel محتاج يتعاد | أعد خطوة ٦٤، ولو بتتكرر قوللي |
| `localhost:8000` نفسه مش فاتح على ويندوز | أوبونتو مقفولة أو الخدمة واقفة | افتح Ubuntu مرة، وبعدها جوه أوبونتو: `systemctl is-active erpnext` |
| الصفحة بتحمّل للأبد بعد سكون الجهاز | WSL وقفت | `wsl --shutdown` من PowerShell، وافتح Ubuntu مرة، واستنى دقيقة |
| الحساب اتقفل بعد محاولات | قفل المحاولات اللي في خطوة ٦٨ | استنى ٥ دقايق، أو من على الكمبيوتر غيّر القيمة من `/app/system-settings` |

---

### الأمان: إنت فاتح إيه بالظبط

- **اللينك مفتوح على الإنترنت.** أي حد يعرف اللينك، من أي جهاز في الدنيا، هيشوف صفحة تسجيل الدخول. مش محتاج حساب Tailscale ولا ينزّل أي برنامج.
- **اللي بيتعرض هو النظام بس.** المنفذ 8000، يعني ERPNext. باقي جهازك، وملفاتك، وأي حاجة تانية على الكمبيوتر مش مفتوحة.
- **الحماية الوحيدة على الباب هي الباسورد.** عشان كده خطوة ٦٧ (باسورد طويل) وخطوة ٦٨ (قفل المحاولات) مش اختياريين في الحالة دي، هما الفرق بين نظام مقفول ونظام مفتوح.
- **متبعتش اللينك لحد.** لو بعته في واتساب أو في جروب، اعتبره مش سري.
- **لو اللينك اتسرب أو حسيت إن حد عرفه:** `tailscale funnel reset` بيقفله في ثانية، وبعدها تقدر تفتحه تاني أو تغيّر اسم الجهاز فاللينك نفسه يتغير.
- **Funnel لسه beta عند Tailscale،** والترافيك بيعدي على سيرفراتهم كـrelay بس مشفّر، هما مش بيشفروا المحتوى.

**بخصوص حصر الدخول على عناوين معينة:** في ERPNext فيه حقل `Restrict IP` في اليوزر، بس مع Funnel مش هيفيدك: كل الطلبات بتوصل للنظام من نفس الجهاز (localhost)، فالنظام شايف نفس العنوان لكل الناس. يعني الحماية الفعلية هنا هي الباسورد وقفل المحاولات، ولو عايز يوزر تاني للموبايل بصلاحيات أقل اعمله من `/app/user`.

---

### التراجع: إزاي ترجّع الوصول محلي بس

### خطوة ٧٠: اقفل الفتح للإنترنت

في PowerShell **كمسؤول**:

```powershell
tailscale funnel reset
```

**تأكد:** `tailscale funnel status` بيرجع من غير أي سطر، واللينك من موبايل على البيانات مش بيفتح.

بكده النظام رجع محلي بس، شغال على `http://localhost:8000` زي الأول، ومفيش حاجة من بره بتوصله.

### خطوة ٧١: اقفل Tailscale على الكمبيوتر (اختياري)

```powershell
tailscale down
```

**تأكد:** `tailscale status` بيقول `Tailscale is stopped`.

### خطوة ٧٢: شيل الجهاز من الشبكة (اختياري)

من <https://login.tailscale.com/admin/machines> اختار الجهاز و`Remove`، وبعدها شيل تطبيق Tailscale من ويندوز لو مش عايزه.

**تأكد:** قائمة الأجهزة فيها اللي انت عايزه بس.

---

### البديل الأضيق: من غير فتح للإنترنت

لو بعدين حسّيت إنك مش عايز اللينك متاح للعالم، فيه طريقة أضيق: الشبكة الخاصة بس. الفرق إن أي جهاز عايز يدخل لازم يكون منزّل Tailscale ومسجّل دخول بحسابك. ساعتها اللي معاه اللينك بس مش هيدخل.

### خطوة ٧٣: بدّل Funnel بـserve

في PowerShell **كمسؤول**:

```powershell
tailscale funnel reset; tailscale serve --bg 8000
```

**تأكد:** `tailscale serve status` بيوريك نفس اللينك، بس المرة دي مش متاح لغير أجهزة شبكتك.

### خطوة ٧٤: نزّل Tailscale على الأجهزة اللي هتدخل

من App Store أو Google Play (أو من tailscale.com/download لأي جهاز تاني)، سجّل دخول بنفس الحساب، وبعدها افتح اللينك.

**تأكد:** اللينك بيفتح من الأجهزة اللي عليها Tailscale، ومش بيفتح من جهاز تاني.

---

## لو وقفت في النص

كل خطوة ليها سطر تأكد. لو وقفت، اعمل الآتي بالترتيب:

1. **شوف آخر خطوة نجحت.** نفّذ سطر «تأكد» بتاعها. لو نجح، يبقى الخطوة اللي بعدها هي اللي وقفت.
2. **شوف رسالة الخطأ.** آخر ٥ سطور منها كفاية، وهي مكتوبة فوق في نفس الشباك.
3. **راجع قسم المشاكل** اللي بعد المحطة اللي وقفت فيها.
4. **كمّل من الخطوة اللي بعدها**، مش من الأول.

تلات خطوات بس مش آمن إنك تعيدها من غير تفكير. اعرف حالتها الأول:

| الخطوة | إزاي تعرف إنها اتعملت | لو اتعملت |
| --- | --- | --- |
| ٣٦ `bench init` | `ls ~/frappe/frappe-bench` | متعملهاش تاني، روح المحطة ٩ |
| ٣٨ `new-site` | `bench --site site1.local list-apps` بيرجع قائمة | متعملهاش تاني، روح المحطة ١٠ |
| ٤٨ `install-app easyorders_bridge` | `list-apps` فيه `easyorders_bridge` | متعملهاش تاني، روح المحطة ١٢ |

أي خطوة تانية (apt، تنزيل، نسخ، build، migrate، الخدمة) آمن إنك تعيدها.

**لو الرسالة مش مفهومة:** ابعت آخر ٥ سطور من الشباك زي ما هي، ومعاها رقم الخطوة.

---

## HRMS: متعملهاش دلوقتي

قسم الموارد البشرية (الحضور، الإجازات، مسير الرواتب، العقود) مش في نواة ERPNext، هو تطبيق منفصل اسمه `hrms`.

جرّبناه على الجهاز وفشل، والسبب عيب معروف عند frappe نفسها (issue مفتوح في ريبو hrms):

```
Module import failed for Expense Claim Type
Error: No module named 'frappe.core.doctype.expense_claim_type'
```

يعني: نسخة `hrms` الحالية مش متوافقة مع نسخة ERPNext v15 الحالية. اللي بيسوء أكتر إن المحاولة الفاشلة بتسيب الموقع فاكر إن hrms مركّب، وبعدها `migrate` بيفشل بـ `No module named 'hrms'`.

**القرار:** التثبيت ده بيطلّع ERPNext كامل من غير hrms. الموظفين والأقسام والدرجات موجودين في نواة ERPNext، الناقص بس الحضور والرواتب والعقود.

**لو جرّبت hrms وظهر خطأ `Expense Claim Type`**، شيله من قائمة تطبيقات الموقع بالأمر ده، وبعدها كمّل من المحطة ١٢:

```bash
cd ~/frappe/frappe-bench && bench --site site1.local mariadb -e "SET SQL_SAFE_UPDATES=0; DELETE FROM \`tabInstalled Application\` WHERE app_name='hrms';" && echo تم
```

**تأكد:** `bench --site site1.local list-apps` مبقاش فيه `hrms`.

---

## الملفات في الريبو

| المسار | إيه فيه | بتستخدمه في |
| --- | --- | --- |
| `README.md` | الدليل ده | من أول خطوة لآخر خطوة |
| `install/erpnext.service` | ملف خدمة systemd اللي بتشغّل الموقع وتخليه شغال | خطوة ٥٣ |
| `install/start-erpnext-on-logon.vbs` | بيفتح WSL من غير شباك عند تسجيل الدخول في ويندوز | خطوة ٥٧ |
| `install/start-erpnext.sh` | تشغيل يدوي بديل، لو systemd مش شغال عندك | بديل للمحطة ١٣ |
| `customizations/apps/easyorders_bridge/` | تطبيق EasyOrders كامل | خطوة ٤٥ |
| `SETUP.md` | الدليل القديم بأوامر مفصّلة ومسارات لينكس وماك وإعداد EasyOrders و Google Drive | مرجع، مش جزء من المسار |
| `CHANGES.md` | التعديلات فوق كود Frappe وحالتها | مرجع |
| `docker-compose.yml` | نسخة Docker، ERPNext بس من غير التطبيق بتاعنا | مش مستخدم هنا |
| `install-erpnext-wsl.sh` | السكربت بتاع ويندوز 10 و11 (WSL2)، بيعمل المحطة ١ لـ١٣ بأمر واحد | الطريقة السريعة، في أول الدليل |
| `install-bench-ubuntu.sh` | السكربت بتاع لينكس (أوبونتو 22.04 و24.04)، نفس الـ١٤ مرحلة | قسم لو الجهاز لينكس |
| `install-bench-macos.sh` | قديم وغير مدعوم (فيه hrms و`git clone`) | **متستخدمهوش** |

---

## حالة التجربة

**السكربت (`install-erpnext-wsl.sh`):** اتجرّب كامل من أوله لآخره على بيئة فيها أوامر وهمية بدل apt و bench و MariaDB و systemd (مفيش صلاحيات root عندي أختبر بيها). اللي اتأكد منه فعلًا: ترتيب المراحل، الاستئناف (تشغيله تاني بيتخطى كل اللي خلص من غير ما يعيد حاجة، ومش بيكرر سطور hooks.py ولا apps.txt)، استخراج الـZIP و`git init`، حقن سطور الأنيميشن في `hooks.py`، ملف الخدمة اللي بيتكتب باليوزر والمسارات الصح، والملخص والباسوردات. اللي **مش** متأكد منه: إن apt و bench الحقيقيين هيقبلوا نفس الأوامر بنفس الترتيب على جهاز نضيف.

**سكربت لينكس (`install-bench-ubuntu.sh`):** نفس البيئة الوهمية ونفس النتيجة: بيخلص لآخره، والاستئناف شغال، والـZIP بيتلاقى في `~/Downloads`. اللي زايد فيه: فحص توزيعة بدل فحص WSL، تفعيل `universe` لو مش مفعّل، ومسار python 3.12 لو النسخة أقدم من 3.11 (ده حال أوبونتو 22.04). ومفيش فيه أي حاجة خاصة بويندوز.

اللي **اتجرب فعلًا** على جهاز ويندوز حقيقي (WSL2، أوبونتو 24.04) في ليلة ٢١ و٢٢ ديسمبر ٢٠٢٦:

- حزم أوبونتو، MariaDB و Redis و cron، وظبط باسورد root بتاع MariaDB.
- node 18 و yarn، وuv و bench 5.32.
- تنزيل ZIP لـ frappe و erpnext، فكّه، و`git init` و`bench init --frappe-path`.
- `new-site`، و`install-app erpnext`، و`install-app easyorders_bridge` بـ`uv pip install -e`.
- `migrate` و`build` و`clear-cache`.
- خدمة systemd اسمها `erpnext` قامت لوحدها، والموقع رد على المتصفح، ودخلت بحساب Administrator مرة واحدة.

اللي **مش متجرب** وبيتكلم من أوامر رسمية أو من تجربة جزئية:

- أوامر `wsl --install` و`wsl --unregister` وملف `.wslconfig`: دي أوامر ويندوز، ومفيش ويندوز عندي أختبرها عليه.
- خطوة ٥٧ (ملف الـVBS في Startup): اتعملت بنفس الفكرة على الجهاز، بس الملف نفسه لسه محتاج أول ريستارت يتأكد منه.
- `bench build` لو الرام أقل من ٤ جيجا متاحة لأوبونتو ممكن يتقتل. ساعتها كرره بعد ما تقفل برامج.
- خطوات HRMS: متعمدة إنها مش موجودة، لأنها فشلت على الجهاز بسبب عيب عند frappe.
- المحطة ١٤ (Tailscale Funnel): الأوامر مكتوبة من توثيق Tailscale الرسمي، وسلوك `bench serve` في قراءة اسم الموقع متأكد منه من كود frappe نفسه. اللي محتاج يتجرب على جهازك: إن Funnel على ويندوز يوصل فعلًا لمنفذ 8000 اللي جوه WSL، وإن إعداد الـFunnel بيرجع لوحده بعد ريستارت. الخطوتين ٦٥ و٦٩ هما اللي بيثبتوا الحاجتين دول.

---

## أسئلة سريعة

**عايز أشغّل الموقع بإيدي من غير الخدمة؟**

```bash
sudo systemctl start erpnext
```

**عايز أوقفه؟**

```bash
sudo systemctl stop erpnext
```

**عايز أشوف اللوج؟**

```bash
sudo journalctl -u erpnext -f
```

**عايز أعرف إيه اللي مركّب؟**

```bash
cd ~/frappe/frappe-bench && bench --site site1.local list-apps
```

**عايز أعرف إصدارات كل حاجة؟**

```bash
cd ~/frappe/frappe-bench && bench version
```

**عايز لينك الموبايل تاني؟**

```powershell
tailscale funnel status
```

**عايز أقفل الوصول من الإنترنت في ثانية؟**

```powershell
tailscale funnel reset
```
