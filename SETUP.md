# التركيب خطوة بخطوة — ويندوز / لينكس / ماك

اختار نظامك من الجدول اللي تحت، وامشي في مساره من أول خطوة لآخر خطوة. كل مسار واقف لوحده: تثبيت Docker، بعدين تشغيل ERPNext، لحد ما الصفحة تفتح على جهازك.

## مقارنة سريعة

| | ويندوز | لينكس | ماك |
| --- | --- | --- | --- |
| هتثبّت إيه | Docker Desktop (بـWSL2) | Docker Engine + compose plugin | Docker Desktop |
| المتطلبات | ويندوز 10/11 (64-bit)، WSL2، Virtualization مفعّل في الـBIOS، 8 جيجا رام | توزيعة 64-bit (Ubuntu/Debian أو Fedora/RHEL)، صلاحية sudo | ماك بمعالج Apple silicon أو Intel، 4 جيجا رام على الأقل (يفضل 8) |
| مساحة فاضية | 20 جيجا | 20 جيجا | 20 جيجا |
| الوقت المتوقع | 15–25 دقيقة | 10–20 دقيقة | 15–25 دقيقة |
| محتاج sudo؟ | لأ | آه، في التثبيت | لأ |
| ملاحظة | Docker Desktop لازم يفضل شغال | أسرع أداء للتلاتة | Apple silicon أسرع من أجهزة Intel |

> أرقام المساحة والوقت تقديرية، مش من دوكس: الصور بتنزل حوالي 1.5 جيجا وبتاخد 5–6 جيجا على القرص بعد الفك، والبيانات بتكبر مع الاستخدام. المتطلبات الرام والـWSL من دوكس الرسمية.

## إيه اللي بيختلف في الأوامر

| الحاجة | ويندوز | لينكس | ماك |
| --- | --- | --- | --- |
| البرنامج اللي بتكتب فيه | PowerShell | Terminal | Terminal |
| sudo | مفيش | آه، في التثبيت بس | مفيش |
| git | من <https://git-scm.com/download/win> | `sudo apt install git` أو `sudo dnf install git` | `xcode-select --install` |
| مكان المشروع | `C:\Users\<اسمك>\erpnext` | `/home/<اسمك>/erpnext` | `/Users/<اسمك>/erpnext` |
| `docker compose` | جاي مع Docker Desktop | جاي مع `docker-compose-plugin` | جاي مع Docker Desktop |

---

# المسار الأول: ويندوز

## أ) تجهيز WSL2

**و.1** — افتح **PowerShell كمسؤول** (كليك يمين على Start ← Terminal (Admin) أو PowerShell (Admin)).

**و.2** — ثبّت WSL:

```powershell
wsl --install
```

**و.3** — اعمل ريستارت للجهاز. المتوقع بعد الريستارت: نافذة Ubuntu بتطلب منك اسم مستخدم وباسورد للينكس.

**و.4** — اتأكد إن النسخة 2:

```powershell
wsl --list --verbose
```

المتوقع: عمود `VERSION` قدام التوزيعة فيه `2`. لو `1`، شغّل `wsl --set-default-version 2`.

> مصدر: <https://learn.microsoft.com/en-us/windows/wsl/install>

## ب) تثبيت Docker Desktop

**و.5** — نزّل Docker Desktop من الموقع الرسمي: <https://www.docker.com/products/docker-desktop/>

**و.6** — شغّل المثبّت، وسيبه على الاختيار الافتراضي **WSL 2** (مش Hyper-V). لو سأل عن restart، اعملها.

**و.7** — افتح **Docker Desktop** من قائمة Start، واستنى أيقونة الحوت في شريط المهام تبقى ثابتة (مش بتحمّل).

**و.8** — في PowerShell، اتأكد إنه شغال:

```powershell
docker --version
```

المتوقع: `Docker version 2x.x.x`.

**و.9** — اتأكد إن Compose موجود:

```powershell
docker compose version
```

المتوقع: `Docker Compose version v2.x.x`.

**و.10 (اختياري)** — لو الجهاز 8 جيجا رام، WSL ممكن ياخد نصها. زوّدها من **WSL Settings** (من قائمة Start) ← **Memory**. محتاج ريستارت لـWSL بعد التغيير. الطريقة التانية ملف `%UserProfile%\.wslconfig` (مصدر: <https://learn.microsoft.com/en-us/windows/wsl/wsl-config>).

## ج) تشغيل ERPNext

**و.11** — نزّل git من <https://git-scm.com/download/win> وثبته، أو نزّل الريبو ZIP من صفحة GitHub (Code ← Download ZIP).

**و.12** — نزّل الريبو:

```powershell
git clone https://github.com/saifelsheikh300/erpnext.git
```

الريبو خاص، فأول مرة هيفتح نافذة تسجيل دخول GitHub — سجّل بحساب `saifelsheikh300`.

**و.13** — ادخل المجلد:

```powershell
cd erpnext
```

**و.14** — شغّل الخدمات:

```powershell
docker compose up -d
```

المتوقع: تنزيل حوالي 1.5 جيجا، وبعدها سطور `Started` لكل خدمة. أول مرة من 5 لـ15 دقيقة.

**و.15** — تابع إنشاء الموقع:

```powershell
docker compose logs -f create-site
```

استنى لحد `sites/common_site_config.json found`، وبعدها `Ctrl + C`.

**و.16** — اتأكد إن كله واقف:

```powershell
docker compose ps
```

**و.17** — افتح المتصفح: <http://localhost:8080> — المستخدم `Administrator` والباسورد `admin`.

**و.18** — غيّر باسورد `Administrator` من إعدادات المستخدم قبل أي حاجة تانية.

---

# المسار التاني: لينكس

## أ) تثبيت Docker — Ubuntu / Debian

**ل.1** — حدّث الحزم:

```bash
sudo apt update
```

**ل.2** — ثبّت المتطلبات:

```bash
sudo apt install ca-certificates curl
```

**ل.3** — اعمل مجلد المفاتيح:

```bash
sudo install -m 0755 -d /etc/apt/keyrings
```

**ل.4** — نزّل مفتاح Docker الرسمي:

```bash
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
```

**ل.5** — خليه مقروء:

```bash
sudo chmod a+r /etc/apt/keyrings/docker.asc
```

**ل.6** — ضيف مستودع Docker (الأمر ده بيتكتب على أكتر من سطر، انسخه كله مرة واحدة):

```bash
sudo tee /etc/apt/sources.list.d/docker.sources <<EOF
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF
```

**ل.7** — حدّث قائمة الحزم:

```bash
sudo apt update
```

**ل.8** — ثبّت Docker و compose:

```bash
sudo apt install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
```

**ل.9** — اتأكد إنه شغال:

```bash
sudo docker run hello-world
```

المتوقع: رسالة فيها `Hello from Docker!`.

> **ديبيان؟** نفس الخطوات، بس رابط المستودع والمفتاح فيهم `debian` بدل `ubuntu`. الأوامر بالتفصيل هنا: <https://docs.docker.com/engine/install/debian/>

## ب) تشغيل docker من غير sudo

**ل.10** — اعمل مجموعة docker (لو موجودة هيقولك، وده تمام):

```bash
sudo groupadd docker
```

**ل.11** — ضيف مستخدمك عليها:

```bash
sudo usermod -aG docker $USER
```

**ل.12** — فعّل التغيير في نفس الجلسة:

```bash
newgrp docker
```

**ل.13** — اتأكد:

```bash
docker run hello-world
```

المتوقع: يشتغل من غير `sudo`.

> مصدر: <https://docs.docker.com/engine/install/linux-postinstall/>

## أ) بديل: تثبيت Docker — Fedora / RHEL

**ف.1** — ضيف مستودع Docker:

```bash
sudo dnf config-manager addrepo --from-repofile https://download.docker.com/linux/fedora/docker-ce.repo
```

**ف.2** — ثبّت Docker و compose:

```bash
sudo dnf install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
```

لو سألك تقبل مفتاح GPG، اتأكد إن البصمة `060A 61C5 1B55 8A7F 742B 77AA C52F EB6B 621E 9F35` وبعدين اقبل.

**ف.3** — شغّله وخليه يشتغل مع البوت:

```bash
sudo systemctl enable --now docker
```

**ف.4** — كرّر خطوات **ل.10** لـ**ل.13** (مجموعة docker و `hello-world`).

## ج) تشغيل ERPNext

**ل.14** — ثبّت git:

```bash
sudo apt install git
```

(على فيدورا: `sudo dnf install git`)

**ل.15** — نزّل الريبو:

```bash
git clone https://github.com/saifelsheikh300/erpnext.git
```

**ل.16** — ادخل المجلد:

```bash
cd erpnext
```

**ل.17** — شغّل الخدمات:

```bash
docker compose up -d
```

**ل.18** — تابع إنشاء الموقع:

```bash
docker compose logs -f create-site
```

**ل.19** — اتأكد إن كله واقف:

```bash
docker compose ps
```

**ل.20** — افتح المتصفح: <http://localhost:8080> — `Administrator` / `admin`، وبعدها غيّر الباسورد.

---

# المسار التالت: ماك

## أ) تثبيت Docker Desktop

**م.1** — اعرف معالج جهازك: قائمة Apple ← **About This Mac**. لو مكتوب `Apple M...` يبقى Apple silicon، ولو `Intel` يبقى Intel.

**م.2** — نزّل النسخة الصح من <https://www.docker.com/products/docker-desktop/>: **Apple silicon** أو **Intel chip**. متخلطش بينهم.

**م.3** — ثبّت: افتح `Docker.dmg` واسحب **Docker** لمجلد **Applications**.

أو من الترمنال (بعد ما تكون نزّلت `Docker.dmg`):

```bash
sudo hdiutil attach Docker.dmg
```

```bash
sudo /Volumes/Docker/Docker.app/Contents/MacOS/install
```

```bash
sudo hdiutil detach /Volumes/Docker
```

> مصدر: <https://docs.docker.com/desktop/setup/install/mac-install/>

**م.4** — افتح **Docker** من Applications، واستنى أيقونة الحوت تبقى ثابتة.

**م.5** — اتأكد:

```bash
docker --version
```

**م.6** — اتأكد من Compose:

```bash
docker compose version
```

**م.7** — ثبّت git:

```bash
xcode-select --install
```

## ب) تشغيل ERPNext

**م.8** — نزّل الريبو:

```bash
git clone https://github.com/saifelsheikh300/erpnext.git
```

**م.9** — ادخل المجلد:

```bash
cd erpnext
```

**م.10** — شغّل الخدمات:

```bash
docker compose up -d
```

**م.11** — تابع إنشاء الموقع:

```bash
docker compose logs -f create-site
```

**م.12** — اتأكد إن كله واقف:

```bash
docker compose ps
```

**م.13** — افتح المتصفح: <http://localhost:8080> — `Administrator` / `admin`، وبعدها غيّر الباسورد.

> **الأداء:** على Apple silicon Docker بيشتغل native وده أسرع طريق. على أجهزة Intel أبطأ وبيستهلك أكتر، فخد بالك لو الجهاز قديم.

---

# إيقاف وتشغيل (التلاتة زي بعض)

```bash
docker compose stop
```

```bash
docker compose start
```

```bash
docker compose down
```

تصفير كامل — **بيمسح كل البيانات**:

```bash
docker compose down -v
```

> ⚠️ `down -v` مش بترجع. استخدمها بس لما تكون عايز تبدأ من الأول.

---

# بعد ما يشتغل: العربي

من قائمة المستخدم ← **My Settings** ← **Language** ← `العربية` ← احفظ.

---

# الجزء المتقدم: نسخة شغل حقيقي (v15 من frappe_docker)

الجزء اللي فوق بيعمل موقع تجريبي اسمه `frontend` وباسوردات مكشوفة. ده بيعمل نسخة تقدر تشتغل عليها فعلاً. الأوامر واحدة في التلاتة — الفرق الوحيد: **لينكس** لو لسه مش في مجموعة docker، حط `sudo` قبل أوامر docker، أو خلص خطوات ل.10–ل.12.

**1** — نزّل frappe_docker الرسمي، فرع v15:

```bash
git clone --branch version-15 https://github.com/frappe/frappe_docker
```

**2** — ادخل عليه:

```bash
cd frappe_docker
```

**3** — اعمل ملف إعداداتك من القالب الرسمي:

```bash
cp example.env custom.env
```

**4** — افتح `custom.env` (ويندوز: `notepad custom.env` — ماك/لينكس: `nano custom.env`) وغيّر:

| المتغير | تحطه إيه |
| --- | --- |
| `ERPNEXT_VERSION` | `v15.129.2` — سيبه زي ما هو |
| `DB_PASSWORD` | باسورد قوي لقاعدة البيانات. سجّله في مكان آمن |
| `HTTP_PUBLISH_PORT` | `8080` |
| `FRAPPE_SITE_NAME_HEADER` | اسم الموقع اللي هتعمله في خطوة 7، مثلًا `erp.local` |

**5** — ابني ملف الـcompose النهائي:

```bash
docker compose --env-file custom.env -f compose.yaml -f overrides/compose.mariadb.yaml -f overrides/compose.redis.yaml -f overrides/compose.noproxy.yaml config > compose.custom.yaml
```

**6** — شغّل الخدمات:

```bash
docker compose -p frappe -f compose.custom.yaml up -d
```

**7** — اعمل الموقع (استنى 10 ثواني بعد اللي فات):

```bash
docker compose -p frappe exec backend bench new-site erp.local --mariadb-user-host-login-scope='172.%.%.%' --install-app erpnext
```

هيسألك: باسورد MariaDB root (اللي كتبته في `DB_PASSWORD`)، وبعدها باسورد `Administrator` الجديد.

**8** — افتح <http://localhost:8080> وسجّل بـ`Administrator` والباسورد اللي كتبته.

**9** — اتأكد إن التطبيقات مركبة:

```bash
docker compose -p frappe exec backend bench --site erp.local list-apps
```

المتوقع: `frappe` و `erpnext`.

---

# الجزء الأخير: تعديلاتنا (لسه)

التعديلات بتتكتب في `CHANGES.md`. لما يبقى فيه كود، بيتحط في `apps.json` وبيتبني image خاص بالأمر الرسمي ده (من دوكس frappe_docker):

```bash
docker build --no-cache --build-arg=FRAPPE_PATH=https://github.com/frappe/frappe --build-arg=FRAPPE_BRANCH=version-15 --secret=id=apps_json,src=apps.json --tag=custom:15 --file=images/layered/Containerfile .
```

وبعدها في `custom.env`: `CUSTOM_IMAGE=custom` و `CUSTOM_TAG=15` و `PULL_POLICY=missing`، وتعيد خطوتي 5 و6.

---

# لو حاجة وقفت

| المشكلة | ويندوز | لينكس | ماك |
| --- | --- | --- | --- |
| `docker: command not found` | Docker Desktop مش شغال — افتحه | Docker مش متثبت أو مش بدأ: `sudo systemctl start docker` | افتح تطبيق Docker |
| `permission denied` على docker | — | اخرج وادخل تاني بعد ل.11، أو `newgrp docker` | — |
| `port is already allocated` | غيّر البورت في `docker-compose.yml` | نفس الكلام | نفس الكلام |
| الصفحة مش بتفتح | استنى دقيقتين وشوف `docker compose logs backend` | نفس الكلام | نفس الكلام |
| `create-site` وقف | `docker compose down` وبعدين `up -d` تاني | نفس الكلام | نفس الكلام |
| نسيت باسورد Administrator | `docker compose exec backend bench --site frontend set-admin-password` | نفس الكلام | نفس الكلام |

---

# المصادر الرسمية

**Docker:**

- ويندوز — <https://docs.docker.com/desktop/setup/install/windows-install/>
- ماك — <https://docs.docker.com/desktop/setup/install/mac-install/>
- WSL — <https://learn.microsoft.com/en-us/windows/wsl/install>
- إعدادات WSL — <https://learn.microsoft.com/en-us/windows/wsl/wsl-config>
- Ubuntu — <https://docs.docker.com/engine/install/ubuntu/>
- Debian — <https://docs.docker.com/engine/install/debian/>
- Fedora — <https://docs.docker.com/engine/install/fedora/>
- بعد التثبيت على لينكس — <https://docs.docker.com/engine/install/linux-postinstall/>

**git:**

- ويندوز — <https://git-scm.com/download/win>
- ماك — <https://git-scm.com/downloads/mac>

**frappe_docker:**

- الـcompose بتاع الجزء الأول: `pwd.yml` فرع `version-15` — <https://github.com/frappe/frappe_docker/blob/version-15/pwd.yml>
- بناء الـcompose: <https://github.com/frappe/frappe_docker/blob/version-15/docs/02-setup/02-build-setup.md>
- تشغيل الخدمات وإنشاء الموقع: <https://github.com/frappe/frappe_docker/blob/version-15/docs/02-setup/03-start-setup.md>
- شرح متغيرات `custom.env`: <https://github.com/frappe/frappe_docker/blob/version-15/docs/02-setup/04-env-variables.md>
- صورة ERPNext: <https://hub.docker.com/r/frappe/erpnext>
