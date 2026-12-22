# دليل التركيب خطوة بخطوة — ERPNext v15 بـ bench

الدليل ده ماشي على التركيب العادي (bench) اللي في مستودع Frappe الرسمي.
كل أمر مكتوب هنا مصدره وثيقة رسمية واللينك جنبه في آخر كل خطوة.
أي أمر مش لاقيينه في وثيقة رسمية مكتوب جنبه بالعربي **«مش متأكد منه»** — متشغّلوش وإنت مش عارف مصدره.

---

## 1) المتطلبات

من صفحة التركيب الرسمية لفريم v15:

| المتطلب | النسخة المطلوبة لـ v14 / v15 |
|---|---|
| MariaDB | 10.6.6 أو أحدث |
| Python | 3.11 أو أحدث |
| NodeJS | 18 أو أحدث |
| Redis | 6 |
| Yarn | 1.12 أو أحدث |
| pip | 20 أو أحدث |
| cron | مطلوب للمهام المجدولة والنسخ الاحتياطي |

المصدر: https://docs.frappe.io/framework/v15/user/en/installation

> **ملاحظة مهمة اكتشفناها بالتجربة:** الوثيقة بتكتب `cron` ضمن المتطلبات، لكن أمر التثبيت اللي فيها **مش بيثبّته**.
> لو مش مثبّت، `bench init` بيفشل في الآخر بالرسالة:
> `FileNotFoundError: [Errno 2] No such file or directory: '/usr/bin/crontab'`
> عشان كده زوّدنا `cron` في أمر التثبيت في الخطوة 2 تحت.

الوثيقة بتدعم رسميًا **macOS** و **Debian/Ubuntu**. لو على ويندوز، الطريقة الرسمية هي Ubuntu جوه WSL.

---

## 2) مقارنة سريعة بين الأنظمة

| الحاجة | Windows | Linux (Ubuntu/Debian) | macOS |
|---|---|---|---|
| الطرفية اللي هتشتغل فيها | Ubuntu داخل WSL2 | الطرفية العادية | Terminal |
| تثبيت الحزم | `apt` جوه WSL | `apt` | `brew` |
| تثبيت MariaDB | `apt install mariadb-server` | `apt install mariadb-server` | `brew install mariadb` (السيرفر) + `brew install mariadb-connector-c` (الموصّل) |
| تشغيل MariaDB | `sudo service mariadb start` | `sudo service mariadb start` | `brew services start mariadb` |
| Node و Yarn | nvm + npm | nvm + npm | nvm + npm (نفس الأوامر) |
| Python | uv | uv | uv (نفس الأوامر) |
| أمر bench | نفسه في التلاتة | نفسه | نفسه |
| البورت | 8000 | 8000 | 8000 |

**ملاحظة على macOS:** وثيقة Frappe الرسمية بتذكر:

```
brew install git redis [email protected] pkg-config mariadb-connector-c
```

و`mariadb-connector-c` ده **موصّل** (connector) مش سيرفر MariaDB. السيرفر نفسه فورمولا اسمها `mariadb`، والسكربت `install-bench-macos.sh` بيثبّت الاتنين. التفاصيل والأوامر كلها في 7.2.

Linux و Windows (عبر WSL) الاتنين موثّقين رسميًا ومجرّبين. سكربت ماك مكتوب من نفس الخطوات بس **متجربش على ماك حقيقي** — لو خطوة وقفت، رسالتها مطبوعة برقمها.

---

## 3) الخطوات

### الخطوة 0 — ويندوز بس: تجهيز WSL2

في PowerShell **كمسؤول**:

```
wsl --install
```

بعد ما يخلص، اعمل ريستارت، وبعدين افتح تطبيق **Ubuntu** من قائمة ابدأ.
من هنا ورايح كل الأوامر بتتكتب جوه طرفية Ubuntu دي.

المصدر: https://learn.microsoft.com/en-us/windows/wsl/install

**Linux و macOS:** مفيش خطوة هنا، كمّل على الخطوة 1.

---

### الخطوة 1 — تحديث قائمة الحزم

**Ubuntu / Debian / WSL:**

```
sudo apt update
```

**macOS:** مفيش أمر تحديث مطلوب. بس لو `brew` مش متثبت:

```
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

المصدر: https://docs.frappe.io/framework/v15/user/en/installation

---

### الخطوة 2 — تثبيت git و Redis و MariaDB و cron

**Ubuntu / Debian / WSL:**

```
sudo apt install git redis-server libmariadb-dev mariadb-server mariadb-client pkg-config cron
```

(الوثيقة بتكتب نفس الأمر من غير `cron` — إحنا زوّدناه بعد ما `bench init` فشل بسببه.)

**macOS:**

```
brew install git redis [email protected] pkg-config mariadb-connector-c
```

وسيرفر MariaDB على ماك: **مش متأكد منه** — الوثيقة مش بتقول أمر ليه. راجع الملاحظة في القسم 2.

المصدر: https://docs.frappe.io/framework/v15/user/en/installation

---

### الخطوة 3 — تشغيل MariaDB وضبط كلمة سر root

**Ubuntu / Debian / WSL** (مفيش systemd في WSL وبعض البيئات، فاستخدم `service`):

```
sudo service mariadb start
```

**macOS:** `brew services start mariadb` — **مش متأكد منه** (مش في الوثيقة).

بعدين أمّن التثبيت واضبط كلمة سر root:

```
sudo mariadb-secure-installation
```

الوثيقة بتقول: لو مطلبتش منك كلمة سر أثناء التثبيت، شغّل الأمر ده بنفسك.
**احفظ كلمة السر دي كويس** — هتحتاجها في الخطوة 8.

> في بيئة زي GitHub Codespaces الأمر ده مش بيسأل أصلاً (root بيدخل بـ unix_socket).
> ساعتها بتتخطاه وتضبط كلمة السر بأمر `ALTER USER` — الطريقة مكتوبة في القسم 4.

المصدر: https://docs.frappe.io/framework/v15/user/en/installation

---

### الخطوة 4 — Node و Yarn

تثبيت nvm (نفس الأمر في التلاتة):

```
curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh | bash
```

بعد كده اقفل الطرفية وافتح واحدة جديدة، أو اعمل `source ~/.bashrc` (أو `~/.zshrc` على ماك).

تثبيت Node:

```
nvm install 24
```

الوثيقة بتقول `24`. ERPNext v15 محتاج **18 أو أحدث** بس، و`24` بيشتغل معاه.

التأكد:

```
node -v
```

تثبيت Yarn:

```
npm install -g yarn
```

المصدر: https://docs.frappe.io/framework/v15/user/en/installation

---

### الخطوة 5 — Python و uv

تثبيت uv (نفس الأمر في التلاتة):

```
curl -LsSf https://astral.sh/uv/install.sh | sh
```

بعدين اقفل الطرفية وافتح واحدة جديدة، أو اعمل `source` لملف الـ rc.

تثبيت Python:

```
uv python install 3.14 --default
```

الوثيقة بتقول إن لـ v15 ينفع تختار بين 3.10 و 3.13، فلو عايز إصدار من دول استخدم نفس الأمر بالرقم:

```
uv python install 3.12 --default
```

المصدر: https://docs.frappe.io/framework/v15/user/en/installation

---

### الخطوة 6 — تثبيت bench

```
uv tool install frappe-bench
```

التأكد إنه اتثبت:

```
bench --version
```

المصدر: https://docs.frappe.io/framework/v15/user/en/installation

---

### الخطوة 7 — إنشاء bench

```
mkdir ~/frappe
cd ~/frappe
bench init --frappe-branch version-15 frappe-bench
```

الوثيقة بتكتب `bench init frappe-bench` بس، والفلاج `--frappe-branch version-15` من `bench init --help` في bench نفسه — من غيره هتجيب أحدث فرع مش v15.

الأمر ده بياخد وقت (بيجيب frappe ويبني الـ assets). لو خلص صح هتلاقي:

```
SUCCESS: Bench frappe-bench initialized
```

المصدر: https://docs.frappe.io/framework/user/en/tutorial/install-and-setup-bench

---

### الخطوة 8 — إنشاء موقع (site)

```
cd ~/frappe/frappe-bench
bench new-site site1.local
```

هيسألك على كلمة سر MariaDB root (اللي عملتها في الخطوة 3)، وبعدين كلمة سر حساب Administrator — احفظها.

المصدر: https://docs.frappe.io/framework/user/en/bench/bench-commands

---

### الخطوة 9 — جلب ERPNext وتثبيته على الموقع

```
bench get-app erpnext --branch version-15 https://github.com/frappe/erpnext
bench --site site1.local install-app erpnext
```

الوثيقة بتكتب `bench get-app erpnext https://github.com/frappe/erpnext`، والفلاج `--branch version-15` من `bench get-app --help` عشان الإصدار يطابق frappe v15.

المصدر: https://docs.frappe.io/framework/user/en/bench/bench-commands

---

### الخطوة 10 — التشغيل وفتح المتصفح

```
bench start
```

سيب الطرفية دي مفتوحة وشغالة. لو عايز تكتب أوامر bench تانية، افتح طرفية جديدة وروح لنفس المجلد.

افتح المتصفح على:

```
http://localhost:8000
```

البورت **8000** مش 8080. هتلاقي صفحة تسجيل الدخول، ادخل بـ Administrator وكلمة السر اللي حطتها في الخطوة 8.

المصدر: https://docs.frappe.io/framework/user/en/tutorial/install-and-setup-bench

---

## 4) لو بتجرّب على GitHub Codespaces (زي ما عملنا)

ده اللي حصل فعليًا عندنا، والفرق بينه وبين التثبيت العادي:

1. **مفيش systemd** — `sudo systemctl enable --now mariadb` بيفشل. استخدم:

```
sudo service mariadb start
```

2. **`apt install mariadb-server` مش بيشغّل السيرفر** — لازم الأمر اللي فوق بعده.

3. **مفيش `crontab`** — الصورة الافتراضية مش فيها cron، و`bench init` بيفشل في الآخر بـ
`FileNotFoundError: [Errno 2] No such file or directory: '/usr/bin/crontab'`. الحل:

```
sudo apt-get install -y cron
```

4. **`sudo mariadb-secure-installation` مش بيسأل** — root شغال بـ unix_socket. اضبط كلمة السر كده:

```
sudo mariadb -e "ALTER USER 'root'@'localhost' IDENTIFIED VIA mysql_native_password USING PASSWORD('كلمة-السر-بتاعتك'); FLUSH PRIVILEGES;"
```

5. **`bench init` محتاج طرفية حقيقية (TTY)** — لو شغّلته بـ `nohup ... &` بيموت بـ
`OSError: [Errno 9] Bad file descriptor`. شغّله في الطرفية عادي واستنى.

6. **البورت** — في Codespaces لازم تعمل Port 8000 عام (Public) من تبويب Ports عشان تفتحه من الموبايل.

---

## 5) البديل: Docker (مش الطريق الأساسي)

لو مش عايز تثبت حاجة على جهازك، فيه مسار Docker. ده **بديل**، والدليل الأساسي فوق هو bench.

الملفات: `docker-compose.yml` في الريبو ده (منسوخ من `pwd.yml` الرسمي في فرع version-15).

```
docker compose -f docker-compose.yml up -d
```

بعدين افتح: `http://localhost:8080`

(لاحظ: Docker بيشتغل على **8080**، وbench على **8000**.)

المصدر: https://github.com/frappe/frappe_docker/blob/version-15/pwd.yml

---

## 6) ربط EasyOrders (اختياري)

القسم ده بيوصّل متجر EasyOrders بـ ERPNext: الطلب الجديد بيتحول **Sales Order** أو **Sales Invoice** (حسب الإعداد)، الدفع عند الاستلام بيتحول **Payment Entry**، والمخزون بيتدفع لـ EasyOrders بعد كل حركة.

الكود كله في `customizations/apps/easyorders_bridge/`. **مفيش أي مفتاح أو سر جوه الملفات** — المفاتيح كلها في شاشة الإعدادات على السيرفر، وبتتخزن مشفّرة.

### 6.1 تركيب التطبيق

لو بتركب النظام بـ `install-bench-ubuntu.sh`، التطبيق ده بيتركب معاه أوتوماتيك في الخطوة 12 — شوف القسم 7. ولو عندك النظام شغال بالفعل وعايز تضيف التطبيق لوحده، أمر واحد من جوه الريبو:

```bash
bash customizations/install_easyorders_bridge.sh site1.local
```

السكربت بيعمل أربع حاجات، وكل واحدة بتقول شكل النجاح:

| الخطوة | إيه اللي بيحصل | شكل النجاح |
|---|---|---|
| 1 | بينسخ التطبيق في `apps/easyorders_bridge` ويثبّته في بيئة الـ bench | `Successfully installed easyorders_bridge` |
| 2 | `bench install-app easyorders_bridge` (بيعمل migrate ويكوّن الجداول) | `Installing easyorders_bridge...` |
| 3 | `bench build` + `clear-cache` | `Done building assets` |
| 4 | يتأكد إن الـ scheduler شغال (عليه دفع المخزون الدوري) | `Scheduler is enabled` |

لو حابب تعملها بإيدك بدل السكربت:

```bash
cd ~/frappe/frappe-bench
cp -r /path/to/erpnext/customizations/apps/easyorders_bridge apps/easyorders_bridge
uv pip install -e apps/easyorders_bridge --python env/bin/python
echo easyorders_bridge >> sites/apps.txt
bench --site site1.local install-app easyorders_bridge
bench build --app easyorders_bridge
bench --site site1.local clear-cache
bench --site site1.local enable-scheduler
```

بعد التركيب هتلاقي ٤ شاشات جديدة:

| الشاشة | إيه فيها |
|---|---|
| `EasyOrders Settings` | المفاتيح والإعدادات (شاشة واحدة) |
| `EasyOrders Order` | جدول الربط: كل طلب متجر ↔ المستند بتاعه (وده اللي بيمنع التكرار) |
| `EasyOrders Item Map` | جدول الربط: كل صنف ↔ منتج/نسخة EasyOrders |
| `EasyOrders Log` | كل نداء داخلي أو خارجي، بالطلب والرد والخطأ |

### 6.2 المفاتيح من بوابة EasyOrders

1. افتح بوابة المطورين عند EasyOrders واعمل تطبيق (App).
2. خد منه `client_id` (بيبدأ بـ `eo_cid_`) و`client_secret` (بيبدأ بـ `eo_sec_` — بيظهر مرة واحدة).
3. سجّل Redirect URL في التطبيق. على سيرفر حقيقي:

```
https://erp.example.com/api/method/easyorders_bridge.api.oauth_callback
```

وانت بتطوّر على جهازك مسموح `http://localhost:8000/api/method/easyorders_bridge.api.oauth_callback`.

4. افتح `/app/easyorders-settings` في ERPNext وحط:
   - **Client ID** و **Client Secret**
   - **Redirect URI** — نفس اللي سجلته بالحرف
   - **Authorize URL** — عنوان صفحة الموافقة من بوابة المطورين

> **نقطة مش واضحة في دوكس EasyOrders:** الدوكس بتكتب عنوان صفحة الموافقة كـ `https://DASHBOARD-HOST/oauth/authorize` وما بتقولش الدومين. عشان كده العنوان حقل في الإعدادات مش قيمة ثابتة في الكود. خده من بوابة المطورين والصقه زي ما هو.

### 6.3 ربط المتجر

من نفس الشاشة اضغط **«اربط EasyOrders»** — هيفتح صفحة الموافقة على EasyOrders، توافق من حساب المتجر، وترجع تاني للإعدادات والتوكن محفوظ لوحده.

بعدها اضغط **«اختبر الاتصال»**: لو ظهر «EasyOrders ردّت» يبقى التوكن شغال. التوكن بيقعد ساعة وبيتجدد لوحده بالـ refresh token، والـ refresh محمي بقفل عشان اتنين ما يجددوش في نفس اللحظة (EasyOrders بتلغي التركيب كله لو الـ refresh token اتستخدم مرتين).

### 6.4 إعدادات لازم تتحدد قبل أول طلب

| الحقل | ليه |
|---|---|
| **نوع المستند** | `Sales Order` أو `Sales Invoice` — ده القرار بتاعك |
| **الشركة** و**المخزن** | المستند بيتعمل عليهم، والمخزون بيتقرأ من المخزن ده |
| **العملة** | لازم نفس عملة المتجر |
| **قائمة الأسعار** | اختياري — الأسعار بتيجي من الطلب نفسه |
| **مجموعة العملاء** و**المنطقة** | بيتحددوا على العميل الجديد |
| **حساب الدفع عند الاستلام** | الحساب اللي بتتقبض فيه الفلوس (مثلاً النقدية) |
| **طرق الدفع COD** | مفاتيح طرق الدفع اللي معناها دفع عند الاستلام، الافتراضي `cod` |
| **حساب الشحن** | مصاريف الشحن بتيجي من المتجر وبتتحط عليه |
| **رحّل المستند تلقائيًا** | لو مقفول، المستند بيفضل مسودة |
| **الغي المستند لما الطلب يتلغي** | مقفول افتراضيًا — الإلغاء بيتسجل في اللوج بس |
| **ابعت المخزون لـ EasyOrders** | تشغيل/إيقاف دفع المخزون |

### 6.5 الـ Webhook

بعد ما تحفظ وفيه «مفعّل»، الحقل **Webhook URL** بيظهر في الإعدادات بالشكل ده:

```
https://erp.example.com/api/method/easyorders_bridge.api.webhook
```

حطه في بوابة EasyOrders في إعدادات الـ webhooks، ومعاه الـ topics دي:

- `orders/created` — طلب جديد
- `orders/updated` — تغيّر حالة الطلب أو الدفع

التوقيع بيبقى **HMAC-SHA256 على `<X-EO-Timestamp>.<raw body>` بمفتاح الـ client secret**، والكود بيتحقق منه قبل أي حاجة، وبيرفض أي توقيع أقدم من ٥ دقايق، وبيتجاهل `event_id` اتشغل قبل كده.

الحدث نفسه **مش بيجيب بيانات الطلب** — بيجيب `resource_id` بس، والكود بيروح يقرأ الطلب من الـ API. عشان كده محتاج توكن شغال، مش توقيع بس.

> **مهم:** EasyOrders بتبعت على https باسم دومين، مش `localhost` ومش IP. لو النظام على جهازك، المتجر مش هيعرف يوصلك — اختبر بـ curl (تحت) أو حط السيرفر ورا نفق https.

### 6.6 تجربة محلية بـ curl وتوقيع

الاختبار ده بيدّي نفس شكل الطلب اللي EasyOrders بتبعته بالظبط.

```bash
BODY='{"event_id":"test-1","topic":"orders/updated","store_id":"store-test","resource_id":"<order-id-من-متجرك>","occurred_at":"2026-12-21T10:00:00Z"}'
TS=$(date +%s)
SECRET='<client secret>'
SIG=$(python3 -c "import hmac,hashlib,sys;print(hmac.new(sys.argv[1].encode(), sys.argv[2].encode()+b'.'+sys.argv[3].encode(), hashlib.sha256).hexdigest())" "$SECRET" "$TS" "$BODY")
curl -i -X POST "http://localhost:8000/api/method/easyorders_bridge.api.webhook" \
  -H "Content-Type: application/json" \
  -H "X-EO-Topic: orders/updated" \
  -H "X-EO-Event-Id: test-1" \
  -H "X-EO-Timestamp: $TS" \
  -H "X-EO-Signature: $SIG" \
  --data-binary "$BODY"
```

شكل النجاح: `HTTP/1.1 200` والرد `{"message":{"ok":true}}`.

جرّب تلات حاجات بعد كده:

| التجربة | اللي تعمله | اللي المفروض تشوفه |
|---|---|---|
| نفس الحدث تاني | نفس الأمر بالظبط | `{"message":{"ok":true,"skipped":"duplicate"}}` — مفيش مستند تاني |
| توقيع غلط | غيّر حرف في `$SIG` | `HTTP/1.1 401` و`{"message":{"ok":false,"error":"invalid_signature"}}` |
| جسم متغيّر بتوقيع قديم | عدّل `BODY` وسيب `$SIG` | `401` برضه |

الطلب اللي بيتبعت في الخلفية بيتسجل في `EasyOrders Log` — لو الـ `resource_id` مش موجود في المتجر هتلاقي صف فيه الخطأ، وده المتوقع في تجربة بتوقيع صح وطلب وهمي.

وعشان تجرب على طلب حقيقي من غير ما تستنى webhook:

```bash
bench --site site1.local execute easyorders_bridge.api.sync_order --kwargs '{"easyorders_order_id": "7d2e4b91-3c5a-4f80-b6e1-a9c0d8f27354"}'
```

### 6.7 لو حاجة مشيت غلط

| العرض | السبب والعلاج |
|---|---|
| `401 invalid_signature` | الـ secret اللي في الإعدادات مش نفس اللي في EasyOrders، أو الساعة على السيرفر مظبوطة غلط (أكتر من ٥ دقايق فرق) |
| `مفيش access token` | اضغط «اربط EasyOrders» تاني، أو الـ refresh token انتهى (٣٠ يوم) |
| `مفيش صنف في ERPNext بالـ SKU` | الـ SKU في EasyOrders مش موجود كـ `Item Code` ولا `Barcode` في ERPNext |
| `الطلب فيه شحن ومفيش حساب شحن` | حدد **حساب الشحن** في الإعدادات |
| المخزون مش بيتحرك | اتأكد إن الصنف `is_stock_item`، وإن الحركة على نفس المخزن اللي في الإعدادات، وإن الـ scheduler شغال |
| كل حاجة باينة تمام بس مفيش مستند | ابص `EasyOrders Log` — كل خطأ هناك بالرسالة الكاملة |

### 6.8 حاجات مش واضحة في دوكس EasyOrders (متعمّد إنها TODO)

1. **عنوان صفحة الموافقة** — الدوكس بتكتب `DASHBOARD-HOST` من غير دومين. عشان كده هو حقل في الإعدادات.
2. **«API key بسيط من الداشبورد»** — الدوكس بتاعة المطورين ما بتذكرش أي مفتاح بسيط للـ Admin API، كلها OAuth 2.0 + PKCE. الكود بيعمل OAuth بس. لو EasyOrders عندها مفتاح بسيط فعلاً، مكانه هنا كخيار تالت في الإعدادات.
3. **مطابقة أصناف النسخ (variants) بالـ SKU** — فلتر المنتجات في الـ API بياخد `sku` و`external_sku` على مستوى المنتج، مش النسخة. فالصنف اللي الـ SKU بتاعه لنسخة بيتعمل له صف في `EasyOrders Item Map` بإيدك مرة واحدة.
4. **رقم التتبع (tracking)** — مفيش حقل ليه على الطلب في الـ API؛ الدوكس بتقول بيتكتب في note. الدالة `add_order_note` موجودة في الكود وجاهزة، بس مفيش حدث بيربطها لحد ما نعرف التتبع جاي منين.
5. **تحديث الحالة من ERPNext لـ EasyOrders** — الكود بيقرأ الحالة من المتجر، مش بيبعتها. لو عايز العكس، ده شغل تاني (فيه `set_order_status` و`set_payment_status` جاهزين).
6. **مصالحة الطلبات القديمة** — `GET /orders` بيرجع آخر ١٤ يوم وبحد أقصى ٥٠٠ طلب. المصالحة الكاملة محتاجة قراءة بالـ id، مش بالليستة.

---

## 7) التطبيقات اللي بتتركب مع بعض — لينكس / ماك / ويندوز

**قاعدة:** أي تطبيق بنضيفه بيتكتب في سكربت التركيب (لينكس وماك) وفي القسم ده، في نفس الـ commit. مفيش «ركّب النظام، وبعدين افتح تيرمنال تاني وركّب حاجة لوحدها».

الترتيب واحد في التلاتة، وكل خطوة بعد اللي قبلها:

```
frappe/bench  →  الموقع (site)  →  erpnext  →  hrms  →  easyorders_bridge  →  accounting_extras  →  migrate  →  build
```

### 7.0 أنا على إيه؟ → أروح على أي قسم

| أنا على | أروح على | الأمر | وقت متوقع |
|---|---|---|---|
| **لينكس** (Ubuntu / Debian) | 7.1 | `DB_ROOT_PASSWORD=... ADMIN_PASSWORD=... bash install-bench-ubuntu.sh` | 15–25 دقيقة |
| **ماك** (Intel أو Apple silicon) | 7.2 | `DB_ROOT_PASSWORD=... ADMIN_PASSWORD=... bash install-bench-macos.sh` | 20–35 دقيقة |
| **ويندوز** 10/11 | 7.3 — WSL2 + أوبونتو، وبعدها أمر لينكس نفسه | `wsl --install -d Ubuntu-24.04` ثم أمر لينكس جوه أوبونتو | 25–40 دقيقة |
| مش عايز أثبّت حاجة على الجهاز | 5 (Docker) | `docker compose up -d` | 5 دقايق — بس من غير hrms وeasyorders_bridge |

**نفس السكربت بيشتغل على ماك؟** لأ. `install-bench-ubuntu.sh` بيستخدم `apt-get` و`systemctl`، ودي مش موجودة على ماك. عشان كده فيه `install-bench-macos.sh` بنفس الـ ١٣ خطوة ونفس الترتيب، بس بأوامر Homebrew (`brew install`، `brew services start mariadb`). من أول `bench init` وطالع الأوامر هي هي بالحرف.

**وويندوز؟** bench مش بيشتغل على ويندوز نفسه. الطريق هو **WSL2 + أوبونتو**، وبعدها نفس أمر لينكس بالحرف (7.3).

### 7.1 لينكس: أمر واحد

```bash
cd ~
git clone https://github.com/saifelsheikh300/erpnext.git
cd erpnext
DB_ROOT_PASSWORD='كلمة-سر-قوية' ADMIN_PASSWORD='كلمة-سر-الإدمن' bash install-bench-ubuntu.sh
```

| الخطوة | إيه اللي بتعمله |
|---|---|
| 1–4 | تحديث الحزم، git و Redis و MariaDB، تشغيلهم، وباسورد root للداتابيز |
| 5–7 | node 18 و yarn، و Python 3.11 بـ uv، وbench |
| 8 | `bench init` على فرع `version-15` |
| 9 | إنشاء الموقع `site1.local` (تقدر تغيّره بـ `SITE=اسم-تاني`) |
| 10 | **erpnext** — `bench get-app --branch version-15 https://github.com/frappe/erpnext` ثم `install-app` |
| 11 | **hrms** — `bench get-app --branch version-15 https://github.com/frappe/hrms` ثم `install-app` |
| 12 | **easyorders_bridge** — بيتنسخ من الريبو نفسه (مفيش تحميل من برّه) ثم `install-app` |
| 12ب | **accounting_extras** — الشيكات وتوزيع الأرباح، بيتنسخ من الريبو نفسه ثم `install-app` |
| 13 | `migrate` ثم `build` ثم `clear-cache`، وبعدها بيطبع التطبيقات المركّبة والدوك تايبس |

**لو عندك ERPNext مركّب بالفعل:** شغّل نفس الأمر زي ما هو. كل خطوة بتتأكد الأول: لو التطبيق موجود في `apps/` مش هتنزّله تاني، ولو مركّب على الموقع مش هتثبته تاني، والآخر بيعمل `migrate` وخلاص.

### 7.2 ماك: أمر واحد برضه

السكربت `install-bench-macos.sh` بيعمل نفس الـ ١٣ خطوة بأوامر Homebrew:

```bash
cd ~
git clone https://github.com/saifelsheikh300/erpnext.git
cd erpnext
DB_ROOT_PASSWORD='كلمة-سر-قوية' ADMIN_PASSWORD='كلمة-سر-الإدمن' bash install-bench-macos.sh
```

إيه اللي بيتغيّر عن لينكس:

| لينكس | ماك |
|---|---|
| `apt-get install ...` | `brew install git pkg-config mariadb-connector-c mariadb redis python@3.11 node@18` |
| `systemctl enable --now mariadb` | `brew services start mariadb` (ونفس الشيء لـ redis) |
| باسورد root لـ MariaDB بـ `sudo mariadb` | `mariadb -u root -e "ALTER USER ..."` (السكربت بيتأكد الأول لو الباسورد متظبط) |
| `wkhtmltopdf` من apt | `brew install --cask wkhtmltopdf` |
| node من nvm | `brew install node@18` + `export PATH="$(brew --prefix node@18)/bin:$PATH"` |

حاجات لازم تعرفها على ماك:

- **Homebrew:** لو مش متثبت، السكربت بيثبّته وبيطلب باسورد الماك. على Apple silicon المسار `/opt/homebrew`، وعلى Intel `/usr/local` — السكربت بيتعامل مع الاتنين.
- **wkhtmltopdf:** محتاجينه للطباعة PDF. لو `brew install --cask` فشل (بيحصل على macOS جديد)، نزّله من <https://wkhtmltopdf.org/downloads.html>.
- **حاجز الأمان في ماك:** أول مرة هيسألك تسمح للتيرمنال يعدّل ملفات أو يشغّل خدمات — وافق.
- **أمانة:** السكربت مكتوب من نفس خطوات لينكس مع أوامر brew الرسمية، بس **متجربش على ماك حقيقي** وقت كتابته. لو خطوة وقفت، رسالتها مطبوعة برقمها وواضح هي عملت إيه.

### 7.3 ويندوز: الطريق هو WSL2 + أوبونتو

**الحقيقة الأول:** bench مش بيشتغل على ويندوز نفسه — محتاج MariaDB وRedis وPython وbench على لينكس، ومفيش نسخة ويندوز منهم بيعملها bench. الطريق اللي بيشتغل هو WSL2 (لينكس جوه ويندوز).

**خطوة 1 — من PowerShell كمسؤول (مرة واحدة):**

```powershell
wsl --install -d Ubuntu-24.04
```

بعد ما يخلص، اعمل ريستارت للجهاز، وافتح **Ubuntu** من قائمة ابدأ. أول مرة هيطلب منك اسم مستخدم وباسورد لينكس (مش باسورد ويندوز).

**خطوة 2 — جوه أوبونتو، نفس أوامر لينكس بالحرف:**

```bash
sudo apt-get update -y
cd ~
git clone https://github.com/saifelsheikh300/erpnext.git
cd erpnext
DB_ROOT_PASSWORD='كلمة-سر-قوية' ADMIN_PASSWORD='كلمة-سر-الإدمن' bash install-bench-ubuntu.sh
```

**خطوة 3 — التشغيل:** `cd ~/frappe/frappe-bench && bench start`، وبعدين افتح من متصفح ويندوز <http://localhost:8000> (WSL بيوصّل localhost لويندوز لوحده).

حاجات خاصة بويندوز:

- **systemd:** لو WSL مش شغال بـ systemd، السكربت بيقع على `service mariadb start` و`service redis-server start` وبيشتغل عادي. لو عايز systemd: حط في `/etc/wsl.conf`:

```ini
[boot]
systemd=true
```

وبعدين من PowerShell: `wsl --shutdown` وافتح Ubuntu تاني.

- **الملفات:** خلي الريبو والـ bench جوه `/home/<user>` في WSL، **مش** على `/mnt/c/...` — الـ bench بطيء جدًا على ملفات ويندوز، وأحيانًا بيفشل في بناء الـ assets.
- **النسخ واللصق:** في تيرمنال Ubuntu استخدم `Ctrl+Shift+V` للصق، أو كليك يمين.
- **من الموبايل أو جهاز تاني:** `bench start` بيسمع جوه WSL. الوصول من برّه محتاج port forwarding أو نفق https — مش جزء من التركيب الأساسي.

### 7.4 التحقق بعد التركيب (نفسه في التلاتة)

```bash
cd ~/frappe/frappe-bench
bench --site site1.local list-apps
```

شكل النجاح — خمس سطور بالأسماء دي بالظبط:

```
frappe
erpnext
hrms
easyorders_bridge
accounting_extras
```

وبعدين تأكيد الدوك تايبس:

```bash
bench --site site1.local execute easyorders_bridge.api.check_install
```

شكل النجاح: `installed_apps` فيها الأربعة، و`doctypes` فيها:

```
EasyOrders Item Map
EasyOrders Log
EasyOrders Order
EasyOrders Settings
```

وللـ accounting_extras، الدوك تايبس دي لازم تفتح من غير خطأ: `/app/cheque` و`/app/partner` و`/app/profit-distribution` و`/app/cheque-log` و`/app/accounting-extras-settings`، والتقارير التلاتة من `/app/query-report/Cheques Due Soon`.

وللـ HRMS، الدوك تايبس دي لازم تفتح من غير خطأ: `/app/employee` و`/app/attendance` و`/app/leave-application` و`/app/salary-slip`.

ولو حاجة ناقصة، أول حاجة تشوفها هي رسالة الخطوة نفسها في السكربت — كل خطوة مطبوعة برقمها.

### 7.5 HRMS: إيه اللي بيجي منه، وإيه اللي مش موجود

**بيجيب:** الموظفين (`Employee`)، الحضور (`Attendance`, `Employee Checkin`, `Attendance Request`)، الورديات (`Shift Type`, `Shift Assignment`)، الإجازات (`Leave Type`, `Leave Allocation`, `Leave Application`)، الرواتب (`Salary Structure`, `Salary Slip`, `Payroll Entry`)، المصاريف (`Expense Claim`)، التقييم والتدريب، والتعيين (`Job Opening`, `Job Applicant`, `Interview`)، وإنهاء الخدمة (`Employee Separation`).

**Employee Contract مش موجود في hrms 15.64.13** — آخر إصدار وقت كتابة السطور دي (ديسمبر ٢٠٢٦). اتأكدنا من فرع `version-15` في ريبو `frappe/hrms`: مفيش دوك تايب بالاسم ده، والبحث في الريبو بيرجع صفر نتائج. يعني لو محتاج عقود موظفين، دي حاجة مخصصة بتتعمل لوحدها، مش حاجة «هتلاقيها جوه HRMS».

---

## 8) تفعيل Google Drive من جوه البرنامج

**قاعدة:** أي تفعيل خارجي (جوجل، EasyOrders، أي خدمة بعدهم) لازم يبقى عنده **زر «خطوات» جوه البرنامج نفسه**، مش كلام في دليل بس. عشان كده الخطوات دي موجودة في مكانين: زر في صفحة Google Drive، ونفس الكلام هنا في الدليل.

### 8.1 الزر فين

افتح صفحة **Google Drive** (`/app/google-drive`) أو صفحة **Google Settings** (`/app/google-settings`). في الفورم فيه زر اسمه **«خطوات تفعيل جوجل درايف»** — بيفتح نافذة عربية فيها الخطوات بالترتيب، وكل خطوة فيها لينك بيوديك على صفحة جوجل الصح، وفيها **العنوان اللي هتحتاجه في جوجل** جاهز للنسخ.

الزر ده من التطبيق `easyorders_bridge` (ملف `public/js/google_drive_steps.js` مربوط في `hooks.py` بـ `doctype_js`). يعني لو التطبيق مش مركّب على الموقع، الزر مش هيظهر.

### 8.2 الخطوات

| # | فين | تعمل إيه |
|---|---|---|
| 1 | <https://console.cloud.google.com/projectcreate> | مشروع جديد. اسمه أي حاجة، اضغط **Create**، واختار المشروع من القايمة اللي فوق — الباقي كله جوه نفس المشروع |
| 2 | <https://console.cloud.google.com/apis/library/drive.googleapis.com> | **Enable** لـ Google Drive API (لو مكتوب Manage يبقى مفعّل) |
| 3 | <https://console.cloud.google.com/apis/credentials/consent> | شاشة الموافقة: **External** (جيميل عادي) أو **Internal** (Google Workspace). اسم التطبيق + إيميل الدعم + **إيميلك في Test users** |
| 4 | <https://console.cloud.google.com/apis/credentials> | **Create credentials ← OAuth client ID ← Web application**، وفي **Authorized redirect URIs** تحط العنوان من 8.3 بالظبط، وبعدين Create |
| 5 | `/app/google-settings` | الصق **Client ID** و **Client Secret**، علّم **Enable**، واحفظ |
| 6 | `/app/google-drive` | اسم المجلد + التكرار (Daily/Weekly) + إيميل الإشعارات + علّم **Enable** و**File Backup**، احفظ، وبعدها اضغط **Authorize Google Drive Access** ووافق بحساب جوجل |
| 7 | `/app/google-drive` + الدرايف | اتأكد: **Last Backup On** فيه وقت، والمجلد موجود في الدرايف جواه ملفات النسخة |

### 8.3 العنوان اللي تحطه في جوجل (redirect URI)

Frappe مش بياخده من إعدادات — بيبنيه من عنوان الموقع نفسه، بالشكل ده:

```
<عنوان-الموقع>/api/method/frappe.integrations.google_oauth.callback
```

الزر في البرنامج بيقرأ المسار من كود frappe اللي شغال على السيرفر وقت الضغط، فمش هتلاقي اختلاف. لكن لو بتكتبه بإيدك، خُد عنوان موقعك من الأمر ده الأول:

```bash
bench --site site1.local execute frappe.utils.get_url --args '[true]'
```

وبعدين زوّد عليه المسار. على تثبيت محلي بيبقى:

```
http://localhost:8000/api/method/frappe.integrations.google_oauth.callback
```

> **ملاحظة مهمة:** في نُسخ frappe الأقدم كان المسار بيروح على ميثود الدرايف مباشرة:
> `/api/method/frappe.integrations.doctype.google_drive.google_drive.authorize_access`.
> على فرع `version-15` الحالي، الـ callback بقى `/api/method/frappe.integrations.google_oauth.callback` وبعدها بيوجّه للدرايف. عشان كده الزر بيقرأه من الكود مش بيكتبه.
>
> والعنوان لازم يكون **نفس** العنوان اللي بتفتح بيه الموقع من برّه (https، والدومين، والبورت). لو الموقع ورا reverse proxy، اتأكد إن `host_name` في `site_config.json` هو العنوان العام.

### 8.4 إزاي تتأكد إنه شغال

1. **Last Backup On** في صفحة Google Drive بيتكتب فيه وقت آخر نسخة.
2. في الدرايف: مجلد بالاسم اللي كتبته، جواه ملفات النسخة (الداتابيز والملفات لو **File Backup** معلّم).
3. لو عايز تجرب فورًا من غير ما تستنى الميعاد:

```bash
bench --site site1.local execute frappe.integrations.doctype.google_drive.google_drive.take_backup
```

ولو ظهر خطأ زي `Click on Authorize Google Drive Access to generate Refresh Token`، يبقى لسه مضغطتش زر الموافقة بعد الحفظ.

### 8.5 أخطاء شائعة

| الخطأ | السبب | الحل |
|---|---|---|
| `redirect_uri_mismatch` | العنوان المسجل في جوجل مش مطابق اللي الموقع بيبعته | انسخه من الزر تاني — خد بالك من http/https والبورت وآخر `/` |
| `Access blocked` / `Error 403: access_denied` | الإيميل مش في **Test users**، أو التطبيق External ومش منشور | ضيف إيميلك في Test users، أو اعمل Publish |
| `invalid_grant` أو النسخ وقف بعد أسبوع | التطبيق في وضع **Testing**، والـ refresh token بيموت بعد ٧ أيام | اعمل **Publish app** أو استخدم **Internal** |
| `Click on Authorize Google Drive Access...` | مفيش refresh token محفوظ | اضغط زر الموافقة بعد الحفظ |
| المجلد مش بيتعمل في الدرايف | غيّرت اسم المجلد بعد الربط | احفظ تاني — Frappe بيصفّر معرّف المجلد ويعمل واحد جديد |
| النسخ شغال بس مفيش ملفات | **File Backup** مش معلّم | علّمه واحفظ |

---

## 9) الشيكات وتوزيع الأرباح (تطبيق accounting_extras)

القسم ده بيضيف حاجتين ERPNext v15 مش فيهم خالص: **دورة حياة الشيك** (مش بس طباعته)، و**توزيع الأرباح على الشركاء**. الكود كله في `customizations/apps/accounting_extras/`، ومفيش أي حساب ولا سر مكتوب جوه الكود — الحسابات كلها في شاشة إعدادات الشركة.

### 9.1 تركيب التطبيق

أمر واحد من جوه الريبو:

```bash
bash customizations/install_accounting_extras.sh site1.local
```

| الخطوة | إيه اللي بيحصل | شكل النجاح |
|---|---|---|
| 1 | بينسخ التطبيق في `apps/accounting_extras` ويثبّته في بيئة الـ bench | `Successfully installed accounting_extras` |
| 2 | `bench install-app accounting_extras` (بيعمل migrate ويكوّن الجداول) | `Installing accounting_extras...` |
| 3 | `bench build` + `clear-cache` | `Done building assets` |
| 4 | بيشغّل اختبارات التطبيق (كل اختبار بيرجع نفسه) | `Ran ... tests ... OK` |

ولو عايز تعملها بإيدك:

```bash
cd ~/frappe/frappe-bench
cp -r /path/to/erpnext/customizations/apps/accounting_extras apps/accounting_extras
uv pip install -e apps/accounting_extras --python env/bin/python
echo accounting_extras >> sites/apps.txt
bench --site site1.local install-app accounting_extras
bench build --app accounting_extras
bench --site site1.local clear-cache
```

بعد التركيب هتلاقي ٥ شاشات و٣ تقارير:

| الشاشة | إيه فيها |
|---|---|
| `Accounting Extras Settings` | صف لكل شركة: الحسابات اللي الشيكات والتوزيع بيترحّلوا عليها |
| `Cheque` | الشيك نفسه: وارد من عميل أو صادر لمورد، وفيه زراير الخطوات |
| `Cheque Log` | سجل كل خطوة: مين عملها وامتى ومن حالة لإيه وبأي قيد |
| `Partner` | الشريك: نسبة الملكية وحساباته |
| `Profit Distribution` | توزيع أرباح فترة: صافي الربح، الأنصبة، وقيد التوزيع |
| `Cheques Due Soon` | تقرير الشيكات المستحقة قريبًا (وبيوضّح المؤجل) |
| `Cheque Balances` | تقرير أرصدة الشيكات حسب الحالة والنوع |
| `Partner Equity` | تقرير حقوق الملكية لكل شريك حتى تاريخ |

### 9.2 إعدادات الشركة — قبل أي شيك أو توزيع

افتح `/app/accounting-extras-settings` واعمل صف للشركة. **التطبيق مش بيخمّن حساب**: كل حقل فاضي بيوقف العملية اللي محتاجاه وبيقول اسم الحقل، مش بيرحّل على أقرب حساب.

| الحقل | ليه |
|---|---|
| **الحساب البنكي للتحصيل** | الشيك الوارد بيدخل عليه لما يتحصّل (قبض من العميل على البنك) |
| **الحساب البنكي للشيكات الصادرة** | الشيك الصادر بيتدفع منه (دفع من البنك للمورد) |
| **حساب مديونية العملاء للشيكات** | اختياري — لو فاضي بياخد `default_receivable_account` من بيانات الشركة |
| **حساب مديونية الموردين للشيكات** | اختياري — لو فاضي بياخد `default_payable_account` |
| **حساب مصروف رسوم الارتجاع** | بيتخصم عليه رسوم الشيك المرتجع |
| **حساب الأرباح المحتجزة** | الطرف المدين في قيد توزيع الأرباح |
| **حساب حقوق الملكية الافتراضي للشريك** | بيتستخدم للشريك اللي مفيش له حساب في بطاقته |
| **مركز التكلفة الافتراضي** | لو الشركة بتطلب مركز تكلفة على القيود |

وبعدها `/app/partner`: اسم الشريك، الشركة، نسبة الملكية، وحساباته (رأس المال / أرباح الشريك / المسحوبات). **مجموع نسب الشركاء النشطين مينفعش يعدي 100%** — التطبيق بيرفض الحفظ ويقول المجموع.

### 9.3 دورة حياة الشيك

الشيك بيتسجل ويترحّل (Submit) وبعدها الحالة بتتحرك بأزرار من **«إجراءات الشيك»**. كل خطوة ليها أثر محاسبي واحد واضح:

| الحالة | إيه اللي بيحصل في الحسابات |
|---|---|
| **مستلم** (Received) | مفيش قيد. الشيك على الورق بس |
| **تحت التحصيل** (Under Collection) | مفيش قيد. اتسلّم للبنك وبيستنى |
| **محصّل** (Collected) | **Payment Entry** واحد: وارد = قبض من مديونية العميل على البنك، وصادر = دفع من البنك على مديونية المورد. الفواتير اللي في جدول المراجع بتتقفل بيه، والعميل/المورد بيتحدد تلقائيًا |
| **مرتجع** (Returned) | **قيد عكسي** مبني على سطور الـ Payment Entry نفسها (نفس الحسابات، نفس الطرف، مدين ودائن متبادلين) + **قيد رسوم** لو البنك خد حاجة |
| **ملغي** (Cancelled) | إلغاء الشيك — ممنوع لو عليه قيود، عشان مفيش قيد يفضل معلّق في الهوا |

**مين يقدر يعمل إيه:**

- `Accounts User`: يسجّل شيك، ويحرّكه (تحت التحصيل / تحصيل / مرتجع). مش معاه إلغاء ولا تعديل بعد الترحيل.
- `Accounts Manager`: كل حاجة، بما فيها الإلغاء والتعديل.
- بعد الترحيل، حقول الشيك المحاسبية (المبلغ، التواريخ، الطرف، الشركة) **مقفولة** — أي محاولة تعديل بترجع برسالة، والتصحيح بيكون بقيد عكسي أو شيك جديد.

**التكرار:** الضغط مرتين على نفس الزرار مبيعملش قيدين. الطريقة: الحالة بتتفحص الأول (الخطوة المسموحة من الحالة دي بس)، وبعدها الصف بيتقفل (`select ... for update`)، ولو القيد موجود أصلاً بيرجع نفسه بدل ما يعمل واحد جديد.

### 9.4 التقارير

| التقرير | بيجاوب على إيه | الفلاتر |
|---|---|---|
| **شيكات مستحقة قريبًا** | أنهي شيك لسه ما اتحصّلش وتاريخ استحقاقه قريب (أو عدّى) — وعمود «مؤجل» بيفرّق الشيك المؤجل | الشركة، عدد الأيام، النوع (وارد/صادر)، اشمل المتأخر |
| **أرصدة الشيكات** | كام شيك وكام فلوس في كل حالة ولكل نوع، خلال فترة | الشركة، من تاريخ، إلى تاريخ |
| **حقوق الملكية لكل شريك** | رصيد رأس المال وحساب الأرباح والمسحوبات وصافي الحقوق لكل شريك، ونسبته من الإجمالي | الشركة، حتى تاريخ |

الروابط: `/app/query-report/Cheques Due Soon` و`/app/query-report/Cheque Balances` و`/app/query-report/Partner Equity`.

### 9.5 توزيع الأرباح

1. `/app/profit-distribution/new` → الشركة والفترة (`من` / `إلى`).
2. **مصدر صافي الربح**: `Ledger` = إيرادات الفترة ناقص مصاريفها من دفتر الأستاذ (زر «احسب من دفتر الأستاذ»)، أو `Manual` = رقم انت بتكتبه.
3. **المبلغ الموزّع**: سيبه = صافي الربح لتوزيع كامل، أو أقل لو هتحتفظ بجزء — والجزء المحتجز بيظهر في عمود لوحده.
4. الجدول بيتعبّى بالشركاء النشطين ونسبهم، والنصيب بيتحسب بالنسبة على المبلغ الموزّع. **مجموع النسب لازم 100%** وإلا الحفظ بيرفض، لأن القيد لازم يغطي المبلغ كله.
5. عند الترحيل بيتعمل **قيد واحد**: مدين على حساب الأرباح المحتجزة بمبلغ التوزيع، ودائن على حساب كل شريك بنصيبه. والقيود بتتراجع قبل الترحيل (`مدين = دائن` وإلا العملية بتقف).

**مفيش توزيع مكرر لنفس الفترة:** لو في توزيع معتمد لنفس الشركة ونفس الفترة، الحفظ بيرفض ويقول رقمه. وإلغاء التوزيع بيلغي القيد بتاعه.

### 9.6 الاختبارات

```bash
# على الموقع: كل الاختبارات، وكل واحد بيرجع نفسه
bench --site site1.local run-tests --app accounting_extras

# قواعد الحساب لوحدها، من غير موقع ولا داتابيز
cd ~/frappe/frappe-bench/apps/accounting_extras
python3 -m unittest accounting_extras.tests.test_calc
```

الاختبارات بتغطي: انتقالات الحالة، توزيع الأنصبة (والقرش الزايد)، توازن القيد، القيد العكسي، الرسوم، منع تكرار التحصيل، منع إلغاء Payment Entry من تحت الشيك، ومنع تعديل المبلغ بعد الترحيل.

### 9.7 لو حاجة مشيت غلط

| الرسالة | السبب | الحل |
|---|---|---|
| `مفيش إعدادات للشركة ...` | مفيش صف إعدادات للشركة | `/app/accounting-extras-settings` واعمل صف ليها |
| `حقل ... فاضي، و... محتاجه` | حساب مطلوب مش متظبط في الإعدادات | ظبط الحقل اللي الرسالة بتسميه |
| `القيد مش متوازن` | مبلغ أو سطر غلط في القيد | العملية اترفضت قبل الترحيل — راجع الشيك أو التوزيع |
| `الشيك حالته ... بالفعل` | ضغطت الزرار مرتين | مفيش حاجة اتعملت — القيد موجود بالفعل |
| `مينفعش الشيك يروح من ... لـ ...` | خطوة مش مسموحة من الحالة الحالية | شوف جدول الحالات في 9.3 |
| `الدفعة ... جاية من الشيك ...` | حد بيحاول يلغي Payment Entry الشيك عمله | سجّل «مرتجع» على الشيك بدل الإلغاء |
| `في توزيع أرباح معتمد لنفس الفترة` | توزيع مكرر | الغي القديم لو غلط، أو غيّر الفترة |
| `نسب الشركاء مجموعها ... ولازم يكون 100%` | النسب مش مكمّلة | عدّل نسب الشركاء في `/app/partner` |
| `الشيك بعملة ... والشركة بعملة ...` | شيك بعملة غير عملة الشركة | مش مدعوم حاليًا — شوف 9.8 |

### 9.8 قرارات محاسبية مفتوحة (محتاجة قرار من سيف)

دي حاجات متعمّد إنها تفضل **إعداد** مش كود، ومفيش فيها تخمين. لحد ما تتقرر، التطبيق بيمشي على اللي مكتوب هنا:

1. **الشيك المستلم قبل التحصيل:** المنفذ حاليًا إنه **مفيش قيد** لحد التحصيل (الشيك مش في دفتر الأستاذ، بس في تقرير الشيكات). لو عايزه يتسجل «أوراق قبض» وقت الاستلام، دي إضافة محتاجة قرار: أنهي حساب، وهل تفضل الفاتورة مفتوحة ولا لأ.
2. **حساب الأرباح المحتجزة:** القيد بيمدّن الحساب اللي في الإعدادات. هل هو «Retained Earnings» ولا حساب «أرباح العام» (Profit for the year)؟ الحسابين موجودين في ERPNext وكل واحد له معنى مختلف في التقارير.
3. **الطرف الدائن في التوزيع:** المنفذ إن النصيب بيتقفل على حساب الشريك (أرباح الشريك، أو رأس المال، أو الافتراضي). لو عايز التوزيع يبقى **مستحق للشريك** (التزام بيتصرف بعدين نقدًا)، الحساب ده لازم يكون حساب مستحق — القرار بتاعك.
4. **رسوم الارتجاع:** المنفذ إنها **مصروف على الشركة**. لو بتتحمّل على العميل (تتضاف على مديونيته)، ده تغيير في القيد محتاج قرار.
5. **صافي الربح:** المنفذ = إيرادات ناقص مصاريف من دفتر الأستاذ، **قبل** أي ضريبة أو توزيع. لو عايزه صافي بعد الضريبة أو من قائمة الدخل بشكل تاني، قول.
6. **التحصيل قبل تاريخ الاستحقاق:** مسموح حاليًا، وبيتسجل في السجل. لو عايزه ممنوع (شيك مؤجل ما يتحصّلش قبل معاده)، قرار.
7. **شيك بعملة غير عملة الشركة:** مرفوض حاليًا برسالة واضحة. دعمه محتاج قرار في فروق العملة.
8. **توزيع جزئي لأكثر من فترة:** التوزيع مربوط بفترة واحدة، وممنوع توزيعين لنفس الفترة. لو عايز توزيع على فترات مختلفة بأرقام يدوية، ده شغال — بس التكرار على نفس الفترة ممنوع.

---

## 10) المصادر

- متطلبات التركيب وأوامر Ubuntu و macOS: https://docs.frappe.io/framework/v15/user/en/installation
- إنشاء bench و`bench start` وبورت 8000: https://docs.frappe.io/framework/user/en/tutorial/install-and-setup-bench
- أوامر `new-site` و`get-app` و`install-app`: https://docs.frappe.io/framework/user/en/bench/bench-commands
- WSL على ويندوز: https://learn.microsoft.com/en-us/windows/wsl/install
- ملف Docker الرسمي: https://github.com/frappe/frappe_docker/blob/version-15/pwd.yml
