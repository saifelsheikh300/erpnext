**الريبو:** <https://github.com/saifelsheikh300/erpnext>

# لينكس: تثبيت ERPNext v15 على أوبونتو

الملف ده للينكس: أوبونتو مباشرة على الجهاز.

**لو إنت على ويندوز 10 أو 11، افتح [windows.md](windows.md). ولو على ويندوز ٧، افتح [windows7.md](windows7.md). ولو عايز تمسح حاجة، [uninstall.md](uninstall.md).**

المتطلبات: أوبونتو 22.04 أو 24.04، ورام 4 جيجا الحد الأدنى (8 مريحة)، و20 جيجا مساحة فاضية، ونت. الوقت من 45 دقيقة لساعة ونص.

**لو أوبونتو على WSL في ويندوز 10 أو 11:** السيرفر يفضل شغال حتى بعد ما تقفل نافذة أوبونتو، لأن المثبّت بيجهّز ملف Startup تلقائيًا.

## لو عندك ويندوز ٧

**ويندوز ٧ مالوش تثبيت مباشر.** لازم أوبونتو الأول، والطريق الوحيد عليه فيرتوال بوكس. اللينكات وخطوات الجهاز الوهمي كلها في [windows7.md](windows7.md)، وبعد ما أوبونتو يقوم، ارجع هنا وكمّل من الجزء ١.

---

## ١. نزّل السكريبت

**الأمر:**

```bash
curl -fsSL https://github.com/saifelsheikh300/erpnext-15/releases/download/installer-latest/install-bench-ubuntu.sh -o ~/install-bench-ubuntu.sh
```

**المفروض يحصل بعده:** مفيش أي رسالة، والملف حجمه **586,666 بايت**. للتأكد:

```bash
sha256sum ~/install-bench-ubuntu.sh
```

لازم يطلع `12f9da6133fa040159811f372bc6caa205e480febfb4dc7d999a4d460e0de39b`.

> اللينك **عام** — مش محتاج تسجيل دخول على GitHub. الملف جوّاه كل التخصيصات، فمش محتاج تنزّل الـZIP بتاع الريبو.

## ٢. شغّل السكريبت وبعده الفحص

**الأمر:**

```bash
curl -fsSL https://github.com/saifelsheikh300/erpnext-15/releases/download/installer-latest/install-bench-ubuntu.sh -o ~/install-bench-ubuntu.sh && { bash ~/install-bench-ubuntu.sh; bash ~/doctor.sh; }
```

الفاصلة المنقوطة (`;`) مقصودة: **`doctor.sh` بيشتغل حتى لو المثبّت رجع بخطأ**، ويصلّح أي حاجة عطلت لوحده. وممكن يستنى لحد **٥ دقايق** لحد ما الخدمة تقوم — ده طبيعي.

bench بيتثبت في `~/.local/bin`. لو الشل قال `command not found`، اتأكد إن `/home/USERNAME/.local/bin` موجود في PATH، وبدّل USERNAME باسم حساب أوبونتو.

Redis بتاع bench على 11000 و13000 بيشتغل تلقائي مع `bench start`؛ لو شغّلته بإيدك، اقفله قبل الخدمة.

لو الخدمة بتعمل restart، شوف `sudo journalctl -u erpnext -n 40 --no-pager`؛ لو ظهر `Address already in use`، فيه Redis قديم شغال.

**المفروض يحصل بعده:** بيطلب باسورد sudo مرة واحدة، وبعدها بيطبع 15 مرحلة، وفي الآخر ملخص فيه لينك النظام والمستخدم والباسورد.

**لو محصلش:** شوف [لو السكريبت فشل](#لو-السكريبت-فشل) تحت.

**لو التركيب وقف في النص أو اتقطع** — الأمر ده بينزّل الملف تاني ويشغّل المثبّت لوحده (بيكمّل من المحطة اللي وقف عندها):

```bash
curl -fsSL https://github.com/saifelsheikh300/erpnext-15/releases/download/installer-latest/install-bench-ubuntu.sh -o ~/install-bench-ubuntu.sh && bash ~/install-bench-ubuntu.sh
```

**ولو عايز تشغّل الفحص والإصلاح في أي وقت بعد كده:**

```bash
bash ~/doctor.sh
```

## ٣. شوف الباسوردات

**الأمر:**

```bash
cat ~/erpnext-passwords.txt
```

**المفروض يحصل بعده:** سطرين، `DBPASS` و`ADMINPASS`. التاني هو باسورد الدخول على ERPNext.

## ٤. افتح النظام

**مفيش أمر في الخطوة دي.** افتح <http://localhost:8000> في المتصفح، وادخل بـ`Administrator` والباسورد من الملف.

**المفروض يحصل بعده:** صفحة تسجيل الدخول ظهرت، ودخلت وشفت القائمة الجانبية.

**إزاي تعرف إن الجزء ده نجح:** `http://localhost:8000` بيفتح صفحة دخول ERPNext، وبتدخل عليها بالباسورد من الملف.

## النسخ الاحتياطي

النسخ الاحتياطي محلي على الجهاز كل 12 ساعة، مع الاحتفاظ بآخر 7 نسخ.

Dropbox اختياري: افتح **Dropbox Settings** ثم **Allow Dropbox Access** ووافق بحسابك.
## الوصول من بره (Ubuntu مباشر، Tailscale Funnel)

**Serve ولا Funnel؟**

- **Serve** — لينك `https://<host>.<tailnet>.ts.net` بيفتح **بس** من الأجهزة اللي داخلة بنفس حساب Tailscale. **خاص**، وده اللي المثبّت بيعمله لوحده.
- **Funnel** — نفس اللينك، بس **متاح على الإنترنت لأي حد يعرفه**، من غير تطبيق Tailscale ولا حساب.

**لو عايز تفتحه للعامة (Funnel):**

```bash
sudo tailscale funnel --bg 8000
```

**وللإيقاف:**

```bash
sudo tailscale funnel --bg off
```

**تحذير:** Funnel بيفتح صفحة دخول ERPNext للعامة. الباسورد المولّد قوي فده مقبول، لكن **لو اللينك اتنشر في أي مكان اقفله فورًا** بالأمر اللي فوق.

**ملاحظة:** الاتنين محتاجين الجهاز شغال ومتصل بالإنترنت. Serve بيتظبط تلقائي مع المثبّت؛ Funnel بتفعّله إنت.

لو عايز تفتح ERPNext من شبكة تانية، نزّل Tailscale على نفس أوبونتو اللي عليه ERPNext وشغّله:

```bash
curl -fsSL https://tailscale.com/install.sh -o /tmp/ts.sh
sudo sh /tmp/ts.sh
rm -f /tmp/ts.sh
sudo tailscale up
```

لو `tailscale up` طبع لينك، افتحه في المتصفح وسجّل بحساب Google المرتبط بـTailscale.

بعدها افتح Funnel للمنفذ 8000:

```bash
sudo tailscale funnel --bg 8000
tailscale funnel status
```

لو Tailscale طلب تفعيل Funnel من لوحة الحساب، وافق هناك ثم أعد أمر Funnel. لو اسم الجهاز في الرابط مش بيتحل عبر DNS، استخدم `tailscale cert` من مجلد مؤقت خارج الريبو:

```bash
TS_CERT_TMP="$(mktemp -d)"
(cd "$TS_CERT_TMP" && sudo tailscale cert my-computer.my-tailnet.ts.net)
sudo rm -rf "$TS_CERT_TMP"
```

بدّل `my-computer.my-tailnet.ts.net` بالاسم الظاهر في رابطك. المجلد المؤقت فيه ملف مفتاح خاص، فامسحه بعد الأمر ولا تنقل الملفات للريبو.

**الأمان والتشغيل:** Funnel يجعل الرابط متاحًا للعامة على الإنترنت. أي حد معه الرابط يقدر يشوف صفحة دخول ERPNext، ولا يحتاج إلى تطبيق Tailscale على الموبايل. الدخول للنظام يتم بيوزر ERPNext وكلمة السر. خلي الكمبيوتر شغال ومتصّل بالإنترنت، واستخدم كلمة سر قوية ولا تشارك الرابط. `--bg` يحفظ الإعداد بعد إعادة التشغيل، لكنه لا يمنع الجهاز من النوم أو قطع النت.

لإيقاف الوصول العام:

```bash
sudo tailscale funnel reset
```

---

## لو السكريبت فشل

السكربت بيقف ويقولك هو في أنهي مرحلة، والأمر اللي فشل، وكود الخروج. أول حاجة تعملها:

**شغّله تاني.**

```bash
bash ~/install-bench-ubuntu.sh
```

هو بيكمّل من مكانه: بيتخطى كل حاجة خلصت (الباسوردات، الـbench، الموقع، التطبيقات) وبيكمل من اللي وقف عنده. أغلب المشاكل بتحل بتشغيل تاني، خصوصًا لو السبب تنزيل اتقطع أو حزمة ما اتنزلتش.

لو وقف تاني في نفس المرحلة، الخطوات اليدوية كلها في [manual.md](manual.md)، بنفس ترقيم المراحل، وشغالة على لينكس زي ما هي.

**الخدمة بتقع (رسالة `No such option '--host'`)، أو الموقع وقف بعد ريستارت، أو الخدمات (`erpnext` / `erpnext-worker` / `erpnext-scheduler`) مش قايمة، أو redis على `11000`/`13000` مش شغال** — أمر واحد بيصلّح كل ده من غير إعادة تثبيت:

```bash
curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext-15/main/fix-services.sh | bash
```

بيكتب الخدمات تاني بنفس نسخة المثبّت الجديد: `erpnext-redis` (redis مستقل على `11000` و`13000`، `Type=forking` فمش بيموت مع إعادة تشغيل الموقع)، ثم `erpnext` بـ`bench serve --port 8000` من غير `--host`، ثم `erpnext-worker` و`erpnext-scheduler` بترتيب مضمون بـ`After=` و`Wants=`. وبيمسح الأول أي Drop-In قديم (`/etc/systemd/system/erpnext.service.d`) لأن الملف ده بيغلب ملف الوحدة. ويعمل `daemon-reload` و`enable --now`، ويطبع حالة كل خدمة وآخر ٢٠ سطر لوج لأي واحدة واقفة. آمن لو اتشغل أكتر من مرة، ومش بيلمس الداتابيز.

**معاك نسخة احتياطية وعايز ترجّعها على جهاز جديد؟** حط الملفات في `~/backups` وشغّل:

```bash
curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext-15/main/restore-backup.sh | bash
```

الخطوات كلها في [restore.md](restore.md).

## ### خلّي الخدمات تقوم لوحدها (التشغيل التلقائي)

الأوامر دي جوه أوبونتو بتخلّي السيرفر يقوم لوحده مع كل تشغيل، من غير ما تفتح أوبونتو ولا تكتب أي حاجة:

```bash
sudo systemctl enable erpnext erpnext-worker erpnext-scheduler erpnext-redis
sudo systemctl start  erpnext erpnext-worker erpnext-scheduler erpnext-redis
systemctl is-active   erpnext erpnext-worker erpnext-scheduler erpnext-redis
curl -s -o /dev/null -w "%{http_code}\n" http://localhost:8000
```

- **الأول (`enable`)** بيفعّل التشغيل التلقائي — الخدمات هتقوم لوحدها مع كل تشغيل للجهاز.
- **التاني (`start`)** بيشغّلهم دلوقتي من غير ما تعيد تشغيل الجهاز.
- **التالت (`is-active`)** لازم يطلّع `active` **أربع مرات**.
- **الرابع (`curl`)** لازم يطلّع `200`.

لو الرقم مش `200`، شوف العطل **١٤** (الفحص الذاتي).

## أعطال شائعة على لينكس

**البيئة هنا:** لينكس (أوبونتو على الجهاز نفسه). نفس الأعطال بتحصل على ويندوز ٧ مع VirtualBox وويندوز ١٠/١١ مع WSL، وكلها موجودة بالتفصيل في [TROUBLESHOOTING.md](TROUBLESHOOTING.md).

### ١) الخدمة واقفة والموقع مش بيفتح

**البيئات:** التلاتة.
**الأعراض:** `http://localhost:8000` مش بيرد، و`systemctl is-active erpnext` بيطلع `inactive` أو `failed`.
**السبب:** redis مش شغال، أو MariaDB واقفة، أو الوحدة فيها أمر غلط.
**الحل:**

```bash
sudo journalctl -u erpnext -n 30 --no-pager
curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext-15/main/fix-services.sh | bash
```

**أمر التحقق:** `systemctl is-active erpnext-redis erpnext erpnext-worker erpnext-scheduler` لازم يطلع أربع `active`، و`curl -I http://localhost:8000` يرجّع `200`.

### ٢) `No such option '--host'`

**البيئات:** التلاتة.
**الأعراض:** `Error: No such option '--host'. Did you mean '--port'?` و`status=2/INVALIDARGUMENT` في اللوج.
**السبب:** الوحدة فيها `bench serve --host 0.0.0.0`، والنسخة الجديدة من bench مش بتقبل الفلاج ده.
**الحل:** شغّل `fix-services.sh` (بيكتب `bench serve --port 8000`).
**أمر التحقق:** `systemctl show erpnext -p ExecStart | grep -c -- '--host'` لازم يطلع `0`.

### ٣) الريدس بيموت بعد إعادة التشغيل

**البيئات:** التلاتة.
**الأعراض:** `Found left-over process (redis-server) in control group... Ignoring`، وبعدها الموقع واقع.
**السبب:** redis كان بيتشغّل من جوه وحدة `erpnext`، وsystemd بيموت العمليات اللي جوه الوحدة لما تعيد تشغيلها.
**الحل:** `fix-services.sh` بيكتب وحدة `erpnext-redis` مستقلة (`Type=forking`) والموقع بيعتمد عليها.
**أمر التحقق:** `redis-cli -p 11000 ping` و`redis-cli -p 13000 ping` لازم يطلعوا `PONG`.

### ٤) الشريط العلوي مش ظاهر

**البيئات:** التلاتة.
**الأعراض:** الموقع شغال بس الشريط اللي فيه البحث والجرس مش موجود.
**السبب:** `desktop:home_page` لسه `setup-wizard`، فـ`desk.js` مش بيبني الشريط.
**الحل:** ٣ أوامر `bench execute` في [TROUBLESHOOTING.md](TROUBLESHOOTING.md) عطل ١.
**أمر التحقق:** في الكونسول: `frappe.boot.home_page` لازم يطلع `workspace`.

### ٥) الموقع بيسمع على `127.0.0.1` بس

**البيئات:** التلاتة.
**الأعراض:** الموقع بيفتح على الجهاز، والموبايل أو Tailscale مش بيوصل.
**السبب:** الخدمة مربوطة على localhost.
**الحل:** `fix-services.sh`.
**أمر التحقق:** `ss -ltn | grep 8000` لازم يوريك `0.0.0.0:8000` أو `*:8000`.

### ٦) لينك raw بيفتح الملف كنص

**البيئات:** التلاتة.
**الأعراض:** المتصفح بيعرض السكربت كنص بدل ما ينزّله.
**السبب:** سلوك raw العادي.
**الحل:** استخدم لينك الـRelease للمثبت، أو `curl … | bash` من غير تنزيل.
**أمر التحقق:** `curl -sIL -o /dev/null -w '%{http_code}' <اللينك>` لازم يطلع `200`.

**إزاي تعرف إن المحطة دي نجحت:** صفحة الدخول بتفتح على `http://localhost:8000`، و`cd ~/frappe/frappe-bench && bench --site site1.local list-apps` بيرجع `frappe` و`erpnext` و`easyorders_bridge`.
