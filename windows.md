**الريبو:** <https://github.com/saifelsheikh300/erpnext>

# ويندوز: تثبيت ERPNext v15 على WSL

الملف ده للويندوز 10 و11 بس: تثبيت WSL وأوبونتو، وبعدها ERPNext بالسكريبت.

**لو إنت على لينكس، افتح [linux.md](linux.md) بدلًا من ده. ولو عايز تمسح حاجة، [uninstall.md](uninstall.md).**

المتطلبات: ويندوز 10 إصدار 2004 (Build 19041) أو أحدث، أو ويندوز 11، والـVirtualization مفعّل من الـBIOS، ورام 8 جيجا (16 مريحة)، و20 جيجا فاضية على `C:`، ونت. الوقت من 45 دقيقة لساعة.

**تلات حاجات خد بالك منهم:**

1. **متخليش الـ bench على `/mnt/c`.** قرص ويندوز بطيء جدًا على bench، والبناء ممكن يفشل. كل حاجة بتتحط في `/home/saif`.
2. **اسم يوزر أوبونتو خليه `saif`.** ملف الخدمة في الريبو مكتوب باسم `saif`، وفيه سطر صغير في [linux.md](linux.md) بيظبطه لو غيّرته.
3. **بعد التثبيت، السيرفر يفضل شغال حتى لو قفلت نافذة أوبونتو، لأن المثبّت بيجهّز ملف Startup تلقائيًا.** الأوامر أثناء التثبيت بتتنفّذ جوه أوبونتو، مش PowerShell.

---

## ١. ثبّت WSL وأوبونتو

**اعمل الجزء ده لو:** جهازك ويندوز 10 أو 11 ومفيهوش أوبونتو، أو عايز تمسحه وتبدأ نضيف.
**متعملهاش لو:** أوبونتو متثبت وجاهز عندك، روح على الجزء ٢ على طول.

الجزء ده بيعمل حاجة واحدة بس: أوبونتو شغال جوه ويندوز. مفيش ERPNext فيه ولا أي حاجة تانية.

### ١.١ شوف عندك إيه على الجهاز

افتح **PowerShell كمسؤول** (كليك يمين على أيقونة ويندوز، واختار `Windows PowerShell (Admin)`).

**الأمر:**

```powershell
wsl -l -v
```

**المفروض يحصل بعده:** يا إما جدول فيه توزيعة (زي `Ubuntu-24.04`)، يا إما رسالة إن مفيش توزيعات متثبتة.

**تعمل إيه بعد كده:** لو فيه توزيعة، كمّل ١.٢. لو مفيش، روح ١.٣ على طول.

### ١.٢ امسح التوزيعة القديمة

**خد بالك:** الأمر ده بيمسح **كل** حاجة جوه أوبونتو، مش ERPNext بس. لو عندك ملفات تانية جواها عايز تحتفظ بيها، خدها الأول على ويندوز.

**الأمر:**

```powershell
wsl --unregister Ubuntu-24.04
```

**المفروض يحصل بعده:** `wsl -l -v` مبقاش فيه `Ubuntu-24.04` خالص.

**لو محصلش:** يبقى اسم التوزيعة مختلف. خد الاسم زي ما هو من ١.١ وحطه مكان `Ubuntu-24.04`.

### ١.٣ ثبّت WSL وأوبونتو

**الأمر:**

```powershell
wsl --install -d Ubuntu-24.04
```

**المفروض يحصل بعده:** رسالة إن التنزيل بدأ، وفي آخرها بيطلب منك ريستارت.

**لو محصلش:** لو `wsl` مش موجود أصلًا، شغّل `wsl --update` وكرر الأمر. لو واقف عند 0%، شغّل `wsl --install --web-download -d Ubuntu-24.04`.

### ١.٤ اعمل ريستارت للجهاز

**مفيش أمر في الخطوة دي.** اقفل الجهاز وافتحه.

**المفروض يحصل بعده:** الجهاز يقوم عادي، و`wsl -l -v` بيوريك `Ubuntu-24.04` وجنبها `2` في خانة VERSION.

### ١.٥ افتح Ubuntu واعمل يوزر

**مفيش أمر في الخطوة دي.** من قائمة ابدأ، افتح `Ubuntu`. أول مرة هيسألك على **اسم مستخدم** و**باسورد**.

اكتب الاسم `saif`، وباسورد تفتكره. الباسورد مش بيظهر وإنت بتكتبه، وده طبيعي.

**المفروض يحصل بعده:** السطر يبقى شكله `saif@DESKTOP-XXXX:~$`. ده الشباك اللي هتشتغل فيه لكل الأوامر الجاية.

**إزاي تعرف إن الجزء ده نجح:** `wsl -l -v` في PowerShell بيوريك `Ubuntu-24.04` وجنبها `VERSION 2`، وجوه أوبونتو السطر بيبدأ بـ`saif@` والأوامر بتشتغل.

---

## ٢. التثبيت بالسكريبت

**اعمل الجزء ده لو:** خلصت الجزء ١ (أوبونتو شغال)، أو أوبونتو متثبت عندك وجاهز.
**متعملهاش لو:** أوبونتو لسه مش متثبت (اعمل الجزء ١ الأول)، أو عندك تثبيت ERPNext قديم لسه على الجهاز (امسحه من [uninstall.md](uninstall.md)).

الجزء ده كامل لوحده: من أوبونتو فاضي، لأوبونتو فيه ERPNext شغال.

### ٢.١ نزّل سكربت التثبيت من كروم على ويندوز

**مفيش أمر في الخطوة دي.** افتح اللينك ده في كروم على ويندوز:

- **السكربت:** <https://github.com/saifelsheikh300/erpnext-15/blob/main/install-erpnext-wsl.sh> واضغط زر التنزيل (⤓) اللي فوق يمين الملف.

السكربت ملف واحد مستقل، وبيحتوي ملفات التخصيصات المطلوبة. مش محتاج تنزّل ZIP للريبو.

**المفروض يحصل بعده:** في مجلد `Downloads` على ويندوز ملف واحد اسمه `install-erpnext-wsl.sh`.

### ٢.٢ انقل السكربت جوه أوبونتو

**الأمر** (في شباك أوبونتو):

```bash
cp "/mnt/c/Users/kanare/Downloads/install-erpnext-wsl.sh" ~
```

**المفروض يحصل بعده:** مفيش أي رسالة. و`ls -l ~/install-erpnext-wsl.sh` بيوريك الملف.

**ملحوظة:** `kanare` ده مثال لاسم يوزر ويندوز، وبيختلف من جهاز لجهاز. تقدر تجيبه من `ls /mnt/c/Users` وتستخدم الاسم اللي يظهر.

### ٢.٣ شغّل السكربت

**الأمر:**

```bash
bash ~/install-erpnext-wsl.sh
```

**المفروض يحصل بعده:** بيطلب باسورد sudo مرة واحدة (باسورد يوزر أوبونتو)، وبعدها بيطبع 15 مرحلة، وفي الآخر ملخص فيه لينك النظام والمستخدم والباسورد.

**لو محصلش:** متشغّلوش تاني على طول، شوف [لو السكربت فشل](#لو-السكربت-فشل) تحت.

### ٢.٣-ب أوامر جاهزة (تركيب + إعادة + فحص)

**الأوامر دي بتغني عن ٢.١ و٢.٢ و٢.٣** — الريبو بقى عام، فمش محتاج تنزيل من المتصفح. كل أمر سطر واحد في بلوك لوحده.

**التركيب وبعده الفحص تلقائيًا:**

```bash
curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext-15/main/install-erpnext-wsl.sh -o ~/install-erpnext-wsl.sh && { bash ~/install-erpnext-wsl.sh; bash ~/src/erpnext-main/customizations/doctor.sh; }
```

الفاصلة المنقوطة (`;`) مقصودة: **الفحص بيشتغل حتى لو المثبّت رجع بخطأ**.

**لو التركيب وقف في النص أو اتقطع** (بينزّل الملف تاني ويشغّل المثبّت لوحده):

```bash
curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext-15/main/install-erpnext-wsl.sh -o ~/install-erpnext-wsl.sh && bash ~/install-erpnext-wsl.sh
```

**الفحص والإصلاح في أي وقت بعد كده** (مسار doctor على WSL مختلف عن أوبونتو العادي):

```bash
bash ~/src/erpnext-main/customizations/doctor.sh
```

### ٢.٤ شوف الباسوردات

**الأمر:**

```bash
cat ~/erpnext-passwords.txt
```

**المفروض يحصل بعده:** سطرين، `DBPASS` و`ADMINPASS`. التاني هو باسورد الدخول على ERPNext، خده في مدير الباسوردات.

### ٢.٥ افتح النظام

**مفيش أمر في الخطوة دي.** من متصفح ويندوز افتح <http://localhost:8000>، وادخل بـ`Administrator` والباسورد من الملف.

**المفروض يحصل بعده:** صفحة تسجيل الدخول ظهرت، ودخلت وشفت القائمة الجانبية.

**إزاي تعرف إن الجزء ده نجح:** `http://localhost:8000` بيفتح صفحة دخول ERPNext من متصفح ويندوز، وبتدخل عليها بالباسورد من الملف.

## النسخ الاحتياطي

النسخ الاحتياطي محلي على الجهاز كل 12 ساعة، مع الاحتفاظ بآخر 7 نسخ.

Dropbox اختياري: افتح **Dropbox Settings** ثم **Allow Dropbox Access** ووافق بحسابك.

**عايز ترجّع نسخة على جهاز جديد؟** حط الملفات في `~/backups` في أوبونتو وشغّل أمر واحد، والخطوات في [restore.md](restore.md).
## الوصول من بره (WSL)

السكريبت بيجهّز Tailscale Funnel كآخر خطوة، بعد ما يخلص التثبيت والفحص الذاتي. أول مرة ممكن يطبع لينك تسجيل دخول Tailscale. افتحه، سجّل بحساب Google المرتبط بـTailscale، ارجع لشباك Ubuntu واضغط Enter. بعدين السكريبت بيشغّل Funnel في الخلفية، والملخص بيعرض اللينك لو اتأكد إنه شغال. لو مفيش إنترنت أو أي خطوة فشلت، هتشوف تحذير، لكن تثبيت ERPNext المحلي بيكمل.

**مهم:** اللينك متاح للعامة على الإنترنت. اللي يفتحه هيشوف صفحة دخول ERPNext، ومش محتاج Tailscale على الموبايل. ادخل بيوزر ERPNext وكلمة السر، وما تبعتش اللينك لحد. الكمبيوتر لازم يفضل شغال ومتصّل بالإنترنت. `--bg` يحفظ Funnel بعد إعادة التشغيل، لكنه مش بيمنع الجهاز من النوم أو فصل النت.

للتأكد من الرابط أو إيقافه من Ubuntu:

```bash
tailscale funnel status
sudo tailscale funnel reset
```

---

## لو السكربت فشل

السكربت مكتوب إنه يقف ويقولك هو في أنهي مرحلة، والأمر اللي فشل، وكود الخروج. أول حاجة تعملها:

**شغّله تاني.**

```bash
bash ~/install-erpnext-wsl.sh
```

هو بيكمّل من مكانه: بيتخطى كل حاجة خلصت (الباسوردات، الـbench، الموقع، التطبيقات) وبيكمل من اللي وقف عنده. أغلب المشاكل بتحل بتشغيل تاني، خصوصًا لو السبب تنزيل اتقطع أو حزمة ما اتنزلتش.

لو وقف تاني في نفس المرحلة، يبقى تكمّل بالخطوات بإيدك. **الخطوات كلها في [manual.md](manual.md)**، والسكربت بيسيب كل اللي خلص في مكانه فمش هتعيد حاجة. خد رقم المرحلة من الرسالة، وافتح المرحلة المقابلة:

| مرحلة السكربت | المرحلة في manual.md |
| --- | --- |
| 0 فحص الجهاز | المتطلبات، فوق |
| 1 الحزم | [المرحلة ٣](manual.md#المرحلة-٣-حزم-أوبونتو-والخدمات) |
| 2 الخدمات (MariaDB و Redis و cron) | [المرحلة ٣](manual.md#المرحلة-٣-حزم-أوبونتو-والخدمات) |
| 3 الباسوردات | [المرحلة ٤](manual.md#المرحلة-٤-الباسوردات-و-mariadb) |
| 4 ضبط MariaDB root | [المرحلة ٤](manual.md#المرحلة-٤-الباسوردات-و-mariadb) |
| 5 node و yarn | [المرحلة ٥](manual.md#المرحلة-٥-node-و-yarn) |
| 6 uv و bench | [المرحلة ٦](manual.md#المرحلة-٦-uv-و-bench) |
| 7 تنزيل المصادر | [المرحلة ٧](manual.md#المرحلة-٧-نزّل-frappe-و-erpnext) |
| 8 bench init | [المرحلة ٨](manual.md#المرحلة-٨-bench-init) |
| 9 إنشاء الموقع | [المرحلة ٩](manual.md#المرحلة-٩-اعمل-الموقع) |
| 10 erpnext | [المرحلة ١٠](manual.md#المرحلة-١٠-ركّب-erpnext) |
| 11 easyorders_bridge والأنيميشن | [المرحلة ١١](manual.md#المرحلة-١١-ركّب-easyorders_bridge) |
| 12 migrate و build | [المرحلة ١٢](manual.md#المرحلة-١٢-migrate-و-build) |
| 13 التشغيل التلقائي | [المرحلة ١٣](manual.md#المرحلة-١٣-التشغيل-التلقائي-وأول-دخول) |
| 14 النسخ الاحتياطي المحلي | [المرحلة ١٤](manual.md#المرحلة-١٤-النسخ-الاحتياطي-المحلي) |
| 15 Tailscale Funnel | [المرحلة ١٥](manual.md#المرحلة-١٥-الوصول-من-بره) |

**حاجات السكربت بيعملها لوحده، وممكن تحتاجك:**

- **الريبو الخاص:** ملفات التخصيصات موجودة جوه سكربت التثبيت، مش محتاج تنزّل ZIP منفصل.
- **تنزيل frappe و erpnext:** لو الشبكة عندك منعت التنزيل (زي ما حصل قبل كده)، السكربت بيقف ويطبع اللينكات. نزّل الملفين من المتصفح في `Downloads` وشغّله تاني.
- **build:** لو فشل بنقص رام، السكربت بيكمّل للآخر وبيسجّلها. بعد ما تقفل برامج: `cd ~/frappe/frappe-bench && bench build`.
- **الأنيميشن:** لو ملفات القائمة الجانبية مش موجودة في التطبيق، بيكمّل وبينبهك، والموقع بيشتغل عادي.

---

## أعطال شائعة على ويندوز ١٠/١١ (WSL)

**البيئة هنا:** ويندوز ١٠/١١ + WSL. نفس الأعطال بتحصل على ويندوز ٧ مع VirtualBox وعلى لينكس، وكلها في [TROUBLESHOOTING.md](TROUBLESHOOTING.md).

### ١) الموقع مش بيفتح بعد ريستارت الويندوز

**البيئات:** التلاتة.
**الأعراض:** بعد ما تقفل الجهاز وتفتحه، `http://localhost:8000` مش بيرد.
**السبب:** الخدمة أو redis مش قاموا، أو أوبونتو نفسها مش شغالة في الخلفية.
**الحل:**

```bash
sudo journalctl -u erpnext -n 30 --no-pager
curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext-15/main/fix-services.sh | bash
```

**أمر التحقق:** `systemctl is-active erpnext-redis erpnext erpnext-worker erpnext-scheduler` أربع `active`.

### ٢) `No such option '--host'` أو `bench start` بيلف

**البيئات:** التلاتة.
**الأعراض:** الخدمة بتقوم ثواني وتقع، أو `status=2/INVALIDARGUMENT`.
**السبب:** الوحدة القديمة كانت بتشغّل `bench start` أو `bench serve --host`.
**الحل:** `fix-services.sh`.
**أمر التحقق:** `systemctl show erpnext -p ExecStart` لازم يبان فيه `bench serve --port 8000` بس.

### ٣) الريدس بيموت بعد إعادة التشغيل

**البيئات:** التلاتة.
**الأعراض:** `Found left-over process (redis-server) in control group... Ignoring`.
**السبب:** redis كان جوه وحدة الموقع.
**الحل:** `fix-services.sh` بيكتب `erpnext-redis` مستقلة.
**أمر التحقق:** `redis-cli -p 11000 ping` و`redis-cli -p 13000 ping` → `PONG`.

### ٤) الشريط العلوي مش ظاهر

**البيئات:** التلاتة.
**الأعراض:** الموقع شغال من غير الشريط اللي فوق.
**السبب:** `desktop:home_page` = `setup-wizard`.
**الحل:** الأوامر في [TROUBLESHOOTING.md](TROUBLESHOOTING.md) عطل ١.
**أمر التحقق:** `frappe.boot.home_page` في الكونسول → `workspace`.

### ٥) Ubuntu مش بتفتح من قائمة ابدأ

**البيئات:** ويندوز ١٠/١١ + WSL.
**الأعراض:** بتدوس على Ubuntu ومفيش حاجة بتحصل، أو بتفتح وتقفل.
**السبب:** التوزيعة اتلغت أو WSL نفسه مقفول.
**الحل:**

```powershell
wsl --status
wsl --list --verbose
```

ولو مفيش توزيعة: `wsl --install -d Ubuntu`، وبعدها شغّل المثبّت من الأول (بيكمّل من مكانه).
**أمر التحقق:** `wsl --list --verbose` بيوريك Ubuntu و`VERSION 2`.

### ٦) الباسوردات اتكتبت في شات

**البيئات:** التلاتة.
**الأعراض:** ملف الباسوردات أو باسورد الأدمن اتبعت في رسالة.
**السبب:** أي حد شاف الرسالة معاه الباسورد.
**الحل:** غيّر باسورد الأدمن من جوه النظام فورًا، وامسح الرسالة والملف:

```bash
rm -f ~/erpnext-passwords.txt
```

**أمر التحقق:** الدخول بالباسورد القديم لازم يرفض.

## حاجات سريعة بعد التثبيت

**عايز أشغّل الموقع بإيدي؟**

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

**عايز لينك الموبايل؟** السكريبت بيجهّز Tailscale Funnel في آخر خطوة؛ شوف قسم [الوصول من بره (WSL)](#الوصول-من-بره-wsl) فوق. لو فشل بسبب الإنترنت أو إعداد Tailscale، بيطبع تحذير وبيسيب ERPNext المحلي شغال.

**جهازك ماك؟** مش مدعوم حاليًا. `install-bench-macos.sh` قديم وفيه hrms و`git clone`، ومحدش جربه.

## التشغيل التلقائي بعد ريستارت الجهاز

### المرحلة ١٣ — أوامر التشغيل التلقائي (جوه أوبونتو)

المرحلة ١٣ في المثبت هي اللي بتخلي السيرفر يقوم لوحده. الأوامر دي هي اللي بتتنفذ:

```bash
sudo systemctl enable erpnext erpnext-worker erpnext-scheduler erpnext-redis
sudo systemctl start  erpnext erpnext-worker erpnext-scheduler erpnext-redis
```

**ده اللي بيخلي السيرفر يقوم لوحده مع كل تشغيل** — من غير ما تفتح أوبونتو ولا تكتب أي أمر.

> **مرة واحدة بس:** بعد تفعيل `systemd`، من PowerShell: `wsl --shutdown` وبعدها افتح Ubuntu تاني — من غيرها systemd مش هيقرا الإعداد الجديد.

**التحقق بأمر واحد:** [`check-autostart.sh`](check-autostart.sh)

```bash
bash ~/check-autostart.sh
```

بيقولك: systemd شغال؟ كل خدمة `enabled` و`active`؟ المنفذ 8000 بيرد 200؟ وجنب كل بند ناقص الحل بتاعه.

**للإلغاء:** `sudo systemctl disable erpnext erpnext-worker erpnext-scheduler erpnext-redis`



المثبت بيفعّل الخدمات (`erpnext`, `erpnext-redis`, `erpnext-worker`, `erpnext-scheduler`)
وبيكتب `systemd=true` في `/etc/wsl.conf`، فالموقع بيقوم لوحده مع WSL.
لو جهازك متثبت قبل التحديث ده، شغّل مرة واحدة:

```bash
bash enable-autostart.sh
```

آمن لو اتشغّل أكتر من مرة، وبيحدد مسار bench لوحده (أو `BENCH_DIR=/path bash enable-autostart.sh`).
بعد أول مرة اعمل `wsl --shutdown` من PowerShell مرة واحدة عشان systemd يشتغل.

### أتأكد إنه شغال؟

```powershell
wsl -d <اسم-التوزيعة> -- curl -s -o /dev/null -w "%{http_code}" http://localhost:8000
```

المتوقع `200`، أو افتح http://localhost:8000 في المتصفح.

### أشغّله بإيدي لو ما قامش

من PowerShell:

```powershell
wsl -d <اسم-التوزيعة> -u root -- systemctl start mariadb erpnext-redis erpnext erpnext-worker erpnext-scheduler
```

من جوه أوبونتو (WSL):

```bash
cd ~/frappe/frappe-bench && bench start
```

اللوج: `~/frappe/frappe-bench/logs/bench-start.log` — وللخدمة: `journalctl -u erpnext -n 40 --no-pager`.

### أشيل التشغيل التلقائي

```bash
sudo systemctl disable erpnext erpnext-worker erpnext-scheduler erpnext-redis
```

ولو كنت مستخدم البديل في `~/.profile`: امسح البلوك المحصور بين
`# >>> erpnext autostart >>>` و `# <<< erpnext autostart <<<`.

## بعد أي استرجاع لنسخة احتياطية

الاسترجاع بيرجّع داتابيز قديمة، فممكن تشيل تطبيقات أو صفوف من مساحة «النسخ الاحتياطية».
بعد كل استرجاع:

```bash
bench --site site1.local migrate
bench --site site1.local list-apps | grep eo_theme
```

لو `eo_theme` مش ظاهر:

```bash
bench --site site1.local install-app eo_theme
bench --site site1.local migrate
```

الـ`migrate` بيرجّع مساحة «النسخ الاحتياطية» وصفوفها من الـfixture بتاع `restore_app`.

## الموارد البشرية والرواتب (hrms) — إجباري

المثبت **بيثبت hrms إجباريًا** (نسخة مثبتة: فرع `version-15`، commit `d3234063`)، وبيتأكد بعد التثبيت
إن `Employee` و`Payroll Entry` و`Salary Slip` موجودين. لو الفحص لقى نقص، المثبت بيقول كده صريح في الآخر
لكن **ERPNext بيفضل شغال**.

لتثبيته على تثبيت موجود قبل التحديث ده:

```bash
cd ~/frappe/frappe-bench
bench get-app --branch version-15 https://github.com/frappe/hrms
bench --site site1.local install-app hrms
bench --site site1.local migrate
```

ملاحظة: لو ظهر `No module named frappe.core.doctype.expense_claim_type`، ده سجل DocType قديم في داتابيز
السايت (غالبًا من نسخة مسترجعة) مش عدم توافق نسخ.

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
