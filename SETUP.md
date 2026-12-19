# التركيب خطوة بخطوة

كل خطوة فيها أمر واحد. النسخ واللصق في PowerShell (ويندوز) أو Terminal (ماك/لينكس).

---

## قبل ما تبدأ: Docker Desktop

**خطوة 0.1** — نزّل Docker Desktop من الموقع الرسمي: <https://www.docker.com/products/docker-desktop/>

**خطوة 0.2** — ثبّته، وشغّله، ولو ويندوز سألك عن WSL2 وافق. سيب البرنامج شغّال في الخلفية (أيقونة الحوت).

**خطوة 0.3** — اتأكد إنه شغّال:

```sh
docker --version
```

المتوقع: سطر فيه `Docker version 2x.x.x`.

**خطوة 0.4** — اتأكد إن Compose موجود:

```sh
docker compose version
```

المتوقع: `Docker Compose version v2.x.x`. لو الأمر ده مش شغال، Docker Desktop قديم — حدّثه.

---

# الجزء الأول: ERPNext v15 يشتغل في 10 دقايق

ده أسرع طريق تشوف بيه النظام شغال. مناسب للتجربة والتعلّم. البيانات بتفضل محفوظة على جهازك لحد ما تمسحها بنفسك.

**خطوة 1.1** — نزّل الريبو:

```sh
git clone https://github.com/saifelsheikh300/erpnext.git
```

الريبو خاص، فأول مرة هيفتح لك نافذة تسجيل دخول GitHub — سجّل بحسابك `saifelsheikh300`.

> مش عندك git؟ من صفحة الريبو على GitHub: الزرار الأخضر **Code** ← **Download ZIP**، وفك الضغط.

**خطوة 1.2** — ادخل على المجلد:

```sh
cd erpnext
```

**خطوة 1.3** — شغّل كل الخدمات:

```sh
docker compose up -d
```

هنا هيبدأ ينزّل حوالي 1 جيجا (صور ERPNext وقاعدة البيانات وRedis). أول مرة بياخد من 3 لـ10 دقايق حسب النت. المتوقع في الآخر: سطور بتقول `Started` لكل خدمة.

**خطوة 1.4** — تابع إنشاء الموقع (ده اللي بيبني قاعدة البيانات):

```sh
docker compose logs -f create-site
```

استنى لحد ما تشوف `sites/common_site_config.json found`، وبعدها الأمر بيقف لوحده. لو شفت `Site frontend already exists` يبقى الموقع اتعمل قبل كده. اضغط `Ctrl + C` للخروج من اللوجز.

**خطوة 1.5** — اتأكد إن كل حاجة واقفة:

```sh
docker compose ps
```

المتوقع: خدمات `backend` و`frontend` و`queue-long` و`queue-short` و`scheduler` و`websocket` و`db` و`redis-cache` و`redis-queue` حالتها `Up`. وحاجات `configurator` و`create-site` حالتها `Exited (0)` — ده طبيعي، دول بيشتغلوا مرة واحدة وبعدين يقفلوا.

**خطوة 1.6** — افتح المتصفح على: <http://localhost:8080>

المتوقع: صفحة تسجيل دخول ERPNext.

- المستخدم: `Administrator`
- الباسورد: `admin`

**خطوة 1.7** — أول حاجة تعملها بعد الدخول: غيّر باسورد `Administrator` من إعدادات المستخدم. الباسورد `admin` ده للتجربة بس.

**خطوة 1.8** — لو عايز تشغّله بالعربي: من قائمة المستخدم ← **My Settings** ← خانة **Language** ← اختار `العربية` ← احفظ. الصفحة هتتقلب عربي.

## إيقاف وتشغيل

**خطوة 1.9** — إيقاف مؤقت (البيانات بتفضل):

```sh
docker compose stop
```

**خطوة 1.10** — تشغيل تاني:

```sh
docker compose start
```

**خطوة 1.11** — قفل كامل (البيانات بتفضل، بتشيل الحاويات بس):

```sh
docker compose down
```

**خطوة 1.12** — تصفير كامل — **بيمسح كل البيانات** (الموقع والفواتير وكل حاجة):

```sh
docker compose down -v
```

> ⚠️ الخطوة 1.12 مش بتترجع. استخدمها بس لما تكون عايز تبدأ من الأول.

---

# الجزء الثاني: نسخة شغل حقيقي (v15 من frappe_docker الرسمي)

الجزء الأول بيعمل موقع تجريبي اسمه `frontend` وباسوردات مكشوفة. الجزء ده بيعمل نسخة تقدر تشتغل عليها فعلاً: باسورد قاعدة بيانات بتاعك، واسم موقع بتختاره، وإعدادات في ملف `.env` بتتحكم فيها.

> لو لسه شغّال الجزء الأول، اقفله الأول بالأمر `docker compose down -v` وانت جوه مجلد `erpnext`.

**خطوة 2.1** — نزّل مشروع frappe_docker الرسمي، فرع v15:

```sh
git clone --branch version-15 https://github.com/frappe/frappe_docker
```

**خطوة 2.2** — ادخل عليه:

```sh
cd frappe_docker
```

**خطوة 2.3** — اعمل ملف الإعدادات بتاعك من القالب الرسمي:

```sh
cp example.env custom.env
```

**خطوة 2.4** — افتح `custom.env` في أي محرر نصوص (على ويندوز: Notepad):

```sh
notepad custom.env
```

اللي هتغيّره:

| المتغير | تحطه إيه |
| --- | --- |
| `ERPNEXT_VERSION` | `v15.129.2` — سايبه زي ما هو، ده آخر إصدار v15 |
| `DB_PASSWORD` | باسورد قوي من عندك لقاعدة البيانات. **اكتبه في مكان آمن** |
| `HTTP_PUBLISH_PORT` | `8080` |
| `FRAPPE_SITE_NAME_HEADER` | اسم الموقع اللي هتعمله في الخطوة 2.7، مثلًا `erp.local` |

`FRAPPE_SITE_NAME_HEADER` مهم: من غيره السيرفر بيدوّر على موقع بنفس اسم الـhost، وانت داخل من `localhost` فمش هيلاقي حاجة.

**خطوة 2.5** — ابني ملف الـcompose النهائي (بيجمع الملف الأساسي مع إضافات MariaDB وRedis وبورت مكشوف):

```sh
docker compose --env-file custom.env -f compose.yaml -f overrides/compose.mariadb.yaml -f overrides/compose.redis.yaml -f overrides/compose.noproxy.yaml config > compose.custom.yaml
```

المتوقع: الأمر بيرجع من غير رسائل، وملف `compose.custom.yaml` بيتعمل. لو فيه خطأ، هيقولك المتغير الناقص.

**خطوة 2.6** — شغّل الخدمات:

```sh
docker compose -p frappe -f compose.custom.yaml up -d
```

**خطوة 2.7** — اعمل الموقع. استنى 10 ثواني بعد الخطوة اللي فاتت، وبعدين:

```sh
docker compose -p frappe exec backend bench new-site erp.local --mariadb-user-host-login-scope='172.%.%.%' --install-app erpnext
```

هيسألك حاجتين:

1. `MySQL root password` — حط اللي كتبته في `DB_PASSWORD`.
2. باسورد الأدمن بتاع ERPNext — اختاره واكتبه في مكان آمن (ده باسورد `Administrator`).

وخليه شغال لحد ما يخلص. المتوقع في الآخر: `Success` أو سطور `Installing erpnext...` بتخلص.

**خطوة 2.8** — افتح المتصفح على: <http://localhost:8080>

المتوقع: صفحة دخول ERPNext. المستخدم `Administrator` والباسورد اللي كتبته في الخطوة 2.7.

**خطوة 2.9** — للتأكد إن الموقع اتعمل فعلاً:

```sh
docker compose -p frappe exec backend bench --site erp.local list-apps
```

المتوقع: `frappe` و`erpnext`.

---

# الجزء الثالث: تعديلاتنا (لسه)

التعديلات بتتكتب في `CHANGES.md`. لما يبقى فيه كود، بيتحط في `apps.json` وبيتبني image خاص بالأمر الرسمي ده (من دوكس frappe_docker، قسم Build custom images):

```sh
docker build --no-cache --build-arg=FRAPPE_PATH=https://github.com/frappe/frappe --build-arg=FRAPPE_BRANCH=version-15 --secret=id=apps_json,src=apps.json --tag=custom:15 --file=images/layered/Containerfile .
```

وبعدها في `custom.env` تحط `CUSTOM_IMAGE=custom` و`CUSTOM_TAG=15` و`PULL_POLICY=missing`، وتعيد خطوة 2.5 و2.6.

---

# لو حاجة وقفت

| المشكلة | الحل |
| --- | --- |
| `docker: command not found` | Docker Desktop مش شغال. افتحه واستنى أيقونة الحوت تبقى ثابتة |
| `port is already allocated` على 8080 | فيه حاجة تانية واخدة البورت. غيّر البورت من `HTTP_PUBLISH_PORT` (أو من `docker-compose.yml` في الجزء الأول) |
| الصفحة مش بتفتح بعد `up -d` | استنى شوية. أول تشغيل بياخد وقت. شوف `docker compose logs backend` |
| `create-site` وقف بـerror | غالبًا قاعدة البيانات لسه مش جاهزة. `docker compose down` وبعدين `docker compose up -d` تاني |
| نسيت باسورد Administrator | `docker compose exec backend bench --site frontend set-admin-password` |
| عايز تبدأ من الأول خالص | `docker compose down -v` وبعدين `docker compose up -d` |

---

# المصادر الرسمية

كل الأوامر فوق منقولة من دوكس frappe_docker الرسمي:

- الـcompose بتاع الجزء الأول: `pwd.yml` في فرع `version-15` — <https://github.com/frappe/frappe_docker/blob/version-15/pwd.yml>
- طريقة التركيب (Try it out): <https://github.com/frappe/frappe_docker/blob/version-15/README.md>
- بناء الـcompose: `docs/02-setup/02-build-setup.md` — <https://github.com/frappe/frappe_docker/blob/version-15/docs/02-setup/02-build-setup.md>
- تشغيل الخدمات وإنشاء الموقع: `docs/02-setup/03-start-setup.md` — <https://github.com/frappe/frappe_docker/blob/version-15/docs/02-setup/03-start-setup.md>
- شرح متغيرات `custom.env`: `docs/02-setup/04-env-variables.md` — <https://github.com/frappe/frappe_docker/blob/version-15/docs/02-setup/04-env-variables.md>
- صورة ERPNext على Docker Hub: <https://hub.docker.com/r/frappe/erpnext>
