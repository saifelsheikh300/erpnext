#!/usr/bin/env bash
# تركيب ERPNext v15 + التطبيقات بتاعتنا بـ bench على Ubuntu / Debian (وكذلك Ubuntu على WSL في ويندوز).
# المصدر: https://docs.frappe.io/framework/user/en/installation
# المتطلبات: مستخدم عنده sudo. الباسوردات بتتمرر كمتغيرات بيئة:
#   DB_ROOT_PASSWORD=... ADMIN_PASSWORD=... bash install-bench-ubuntu.sh
#
# السكربت idempotent: لو حاجة مركّبة بالفعل، بيتخطاها ويكمّل — فتقدر تشغّله تاني في أي وقت.
# الترتيب: frappe/bench → الموقع → erpnext → hrms → easyorders_bridge → migrate.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SITE="${SITE:-site1.local}"
BENCH_DIR="$HOME/frappe/frappe-bench"

step() { echo; echo "========== $* =========="; }

: "${DB_ROOT_PASSWORD:?حط DB_ROOT_PASSWORD}"
: "${ADMIN_PASSWORD:?حط ADMIN_PASSWORD}"

step "1/13 تحديث الحزم"
sudo apt-get update -y

step "2/13 تثبيت git و redis و MariaDB"
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y git redis-server libmariadb-dev mariadb-server mariadb-client pkg-config

step "3/13 تشغيل MariaDB و Redis"
sudo systemctl enable --now mariadb || sudo service mariadb start
sudo systemctl enable --now redis-server || sudo service redis-server start

step "4/13 باسورد root لقاعدة البيانات"
sudo mariadb -e "ALTER USER 'root'@'localhost' IDENTIFIED VIA mysql_native_password USING PASSWORD('${DB_ROOT_PASSWORD}'); FLUSH PRIVILEGES;"

step "5/13 nvm + node 18 + yarn"
export NVM_DIR="$HOME/.nvm"
if [ ! -s "$NVM_DIR/nvm.sh" ]; then
  curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh | bash
fi
. "$NVM_DIR/nvm.sh"
nvm install 18
nvm use 18
node -v
npm install -g yarn

step "6/13 uv + python 3.11"
if [ ! -x "$HOME/.local/bin/uv" ]; then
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

step "12/13 easyorders_bridge (ربط متجر EasyOrders)"
if [ ! -d apps/easyorders_bridge ]; then
  cp -r "$HERE/customizations/apps/easyorders_bridge" apps/easyorders_bridge
  rm -rf apps/easyorders_bridge/.git
else
  echo "apps/easyorders_bridge already there - refreshing its files"
  cp -r "$HERE/customizations/apps/easyorders_bridge/." apps/easyorders_bridge/
fi
# الإديتابل إنستول آمن يتكرر، وبيضمن إن التطبيق موجود في env بتاع الـ bench
uv pip install -e apps/easyorders_bridge --python env/bin/python
grep -qx easyorders_bridge sites/apps.txt 2>/dev/null || echo easyorders_bridge >> sites/apps.txt
if ! bench --site "$SITE" list-apps | cut -d' ' -f1 | grep -qx easyorders_bridge; then
  bench --site "$SITE" install-app easyorders_bridge
else
  echo "easyorders_bridge already installed on $SITE"
fi

step "13/13 migrate + build + تحقق"
bench --site "$SITE" migrate
bench build
bench --site "$SITE" clear-cache

echo
echo "--- التطبيقات على $SITE:"
bench --site "$SITE" list-apps
echo
echo "--- دوك تايبس easyorders_bridge:"
bench --site "$SITE" execute easyorders_bridge.api.check_install

cat <<'MSG'

خلص. شغّل: cd ~/frappe/frappe-bench && bench start

بعد كده:
- افتح http://localhost:8000 (المستخدم Administrator والباسورد اللي مررته في ADMIN_PASSWORD)
- EasyOrders: /app/easyorders-settings — حط المفاتيح، وده القسم 6 في SETUP.md
- HRMS: /app/employee و /app/attendance و /app/salary-slip
MSG
