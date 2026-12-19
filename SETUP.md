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
| تثبيت MariaDB | `apt install mariadb-server` | `apt install mariadb-server` | `brew install mariadb` — **مش متأكد منه** (شوف ملاحظة تحت) |
| تشغيل MariaDB | `sudo service mariadb start` | `sudo service mariadb start` | `brew services start mariadb` — **مش متأكد منه** |
| Node و Yarn | nvm + npm | nvm + npm | nvm + npm (نفس الأوامر) |
| Python | uv | uv | uv (نفس الأوامر) |
| أمر bench | نفسه في التلاتة | نفسه | نفسه |
| البورت | 8000 | 8000 | 8000 |

**ملاحظة على macOS (بصراحة):** أمر Homebrew اللي في الوثيقة الرسمية هو:

```
brew install git redis [email protected] pkg-config mariadb-connector-c
```

ودي بتثبّت **موصّل** MariaDB (connector) مش سيرفر MariaDB نفسه. الوثيقة مش بتقول أمر تثبيت السيرفر على ماك.
الأمر المتعارف عليه `brew install mariadb` مكتوب فوق وعليه علامة «مش متأكد منه» لأنه **مش موجود في الوثيقة** — جرّبه على مسؤوليتك أو اسأل في منتدى Frappe.
Linux و Windows (عبر WSL) الاتنين موثّقين رسميًا ومجرّبين.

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

## 6) المصادر

- متطلبات التركيب وأوامر Ubuntu و macOS: https://docs.frappe.io/framework/v15/user/en/installation
- إنشاء bench و`bench start` وبورت 8000: https://docs.frappe.io/framework/user/en/tutorial/install-and-setup-bench
- أوامر `new-site` و`get-app` و`install-app`: https://docs.frappe.io/framework/user/en/bench/bench-commands
- WSL على ويندوز: https://learn.microsoft.com/en-us/windows/wsl/install
- ملف Docker الرسمي: https://github.com/frappe/frappe_docker/blob/version-15/pwd.yml
