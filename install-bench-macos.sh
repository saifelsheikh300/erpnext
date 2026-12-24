#!/usr/bin/env bash
# تركيب ERPNext v15 + التطبيقات بتاعتنا بـ bench على ماك (Intel أو Apple silicon).
# نفس خطوات install-bench-ubuntu.sh بالظبط، بس بأوامر Homebrew بدل apt.
# المتطلبات: مستخدم عادي، وHomebrew (السكربت بيثبّته لو ناقص).
#   DB_ROOT_PASSWORD=... ADMIN_PASSWORD=... bash install-bench-macos.sh
#
# السكربت idempotent: تشغيله تاني بيتخطى اللي مركّب ويكمّل.
# ملاحظة أمانة: السكربت ده مكتوب من نفس خطوات لينكس مع أوامر brew الرسمية،
# بس **متجربش على ماك حقيقي** وقت كتابته. لو خطوة وقفت، رسالتها مطبوعة برقمها.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SITE="${SITE:-site1.local}"
BENCH_DIR="$HOME/frappe/frappe-bench"

step() { echo; echo "========== $* =========="; }

: "${DB_ROOT_PASSWORD:?حط DB_ROOT_PASSWORD}"
: "${ADMIN_PASSWORD:?حط ADMIN_PASSWORD}"

step "1/13 التأكد من Homebrew"
if ! command -v brew >/dev/null 2>&1; then
  echo "مفيش Homebrew. السكربت بيثبّته (هيطلب منك الباسورد بتاع الماك):"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
if [ -x /opt/homebrew/bin/brew ]; then eval "$(/opt/homebrew/bin/brew shellenv)"; fi
if [ -x /usr/local/bin/brew ]; then eval "$(/usr/local/bin/brew shellenv)"; fi
brew --version

step "2/13 تثبيت git و MariaDB و Redis و Python و Node"
brew install git pkg-config mariadb-connector-c mariadb redis python@3.11 node@18 || true
brew install --cask wkhtmltopdf || echo "wkhtmltopdf: لو فشل، ثبّته من https://wkhtmltopdf.org/downloads.html (محتاجينه للطباعة PDF)"

step "3/13 تشغيل MariaDB و Redis"
brew services start mariadb
brew services start redis
sleep 3

step "4/13 باسورد root لقاعدة البيانات"
if mariadb -u root -p"${DB_ROOT_PASSWORD}" -e "select 1" >/dev/null 2>&1; then
  echo "باسورد root مضبوط بالفعل"
else
  mariadb -u root -e "ALTER USER 'root'@'localhost' IDENTIFIED BY '${DB_ROOT_PASSWORD}'; FLUSH PRIVILEGES;"
  echo "الباسورد اتضبط"
fi

step "5/13 node 18 + yarn"
export PATH="$(brew --prefix node@18)/bin:$PATH"
node -v
npm install -g yarn

step "6/13 uv + python 3.11"
if ! command -v uv >/dev/null 2>&1; then
  curl -LsSf https://astral.sh/uv/install.sh | sh
fi
export PATH="$HOME/.local/bin:$PATH"
uv python install 3.11 --default

step "7/13 bench CLI"
uv tool install frappe-bench
export PATH="$HOME/.local/bin:$PATH"
bench --version

step "8/13 bench init (فرع version-15)"
mkdir -p "$HOME/frappe"
cd "$HOME/frappe"
if [ ! -d frappe-bench ]; then
  bench init --frappe-branch version-15 frappe-bench
fi
cd "$BENCH_DIR"

step "9/13 إنشاء الموقع ($SITE)"
if [ ! -d "sites/$SITE" ]; then
  bench new-site "$SITE" --db-root-password "$DB_ROOT_PASSWORD" --admin-password "$ADMIN_PASSWORD"
bench set-config -g root_password "$DB_ROOT_PASSWORD"
fi

step "10/13 ERPNext (الأساسي)"
if [ ! -d apps/erpnext ]; then
  bench get-app --branch version-15 https://github.com/frappe/erpnext
fi
grep -qx erpnext sites/apps.txt 2>/dev/null || echo erpnext >> sites/apps.txt
if ! bench --site "$SITE" list-apps | cut -d' ' -f1 | grep -qx erpnext; then
  bench --site "$SITE" install-app erpnext
else
  echo "erpnext already installed on $SITE"
fi

step "11/13 HRMS (الحضور والإجازات والرواتب)"
if [ ! -d apps/hrms ]; then
  bench get-app --branch version-15 https://github.com/frappe/hrms
fi
grep -qx hrms sites/apps.txt 2>/dev/null || echo hrms >> sites/apps.txt
if ! bench --site "$SITE" list-apps | cut -d' ' -f1 | grep -qx hrms; then
  bench --site "$SITE" install-app hrms
else
  echo "hrms already installed on $SITE"
fi

step "12/13 eo_bridge (ربط إيزي أوردرز)"
if [ ! -d apps/eo_bridge ]; then
  cp -r "$HERE/eo_bridge" apps/eo_bridge
  rm -rf apps/eo_bridge/.git
else
  echo "apps/eo_bridge already there - refreshing its files"
  cp -r "$HERE/eo_bridge/." apps/eo_bridge/
fi
uv pip install -e apps/eo_bridge --python env/bin/python
grep -qx eo_bridge sites/apps.txt 2>/dev/null || echo eo_bridge >> sites/apps.txt
if ! bench --site "$SITE" list-apps | cut -d' ' -f1 | grep -qx eo_bridge; then
  bench --site "$SITE" install-app eo_bridge
else
  echo "eo_bridge already installed on $SITE"
fi
if bench --site "$SITE" list-apps | cut -d' ' -f1 | grep -qx easyorders_bridge; then
  echo "تنبيه: easyorders_bridge القديم مركّب — الأفضل: bench --site $SITE uninstall-app easyorders_bridge --yes"
fi

step "13/13 migrate + build + تحقق"
bench --site "$SITE" migrate
bench build
bench --site "$SITE" clear-cache

echo
echo "--- التطبيقات على $SITE:"
bench --site "$SITE" list-apps
echo
echo "--- فحص eo_bridge:"
bench --site "$SITE" execute frappe.db.exists --args '["DocType", "EO Order Link"]'

cat <<'MSG'

خلص. شغّل: cd ~/frappe/frappe-bench && bench start

بعد كده:
- افتح http://localhost:8000 (Administrator + الباسورد اللي مررته)
- EasyOrders: /app/easyorders-settings — المفاتيح والخطوات في قسم 6 من SETUP.md
- جوجل درايف: /app/google-drive — وفيه زر «خطوات تفعيل جوجل درايف» (قسم 8)
- HRMS: /app/employee و /app/attendance و /app/salary-slip
MSG
