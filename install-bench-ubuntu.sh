#!/usr/bin/env bash
# تركيب ERPNext v15 بـbench على Ubuntu / Debian.
# المصدر: https://docs.frappe.io/framework/user/en/installation
# المتطلبات: مستخدم عنده sudo. الباسوردات بتتمرر كمتغيرات بيئة:
#   DB_ROOT_PASSWORD=... ADMIN_PASSWORD=... bash install-bench-ubuntu.sh
set -euo pipefail

step() { echo; echo "========== $* =========="; }

: "${DB_ROOT_PASSWORD:?حط DB_ROOT_PASSWORD}"
: "${ADMIN_PASSWORD:?حط ADMIN_PASSWORD}"

step "1/10 تحديث الحزم"
sudo apt-get update -y

step "2/10 تثبيت git و redis و MariaDB"
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y git redis-server libmariadb-dev mariadb-server mariadb-client pkg-config

step "3/10 تشغيل MariaDB و Redis"
sudo systemctl enable --now mariadb || sudo service mariadb start
sudo systemctl enable --now redis-server || sudo service redis-server start

step "4/10 باسورد root لقاعدة البيانات"
sudo mariadb -e "ALTER USER 'root'@'localhost' IDENTIFIED VIA mysql_native_password USING PASSWORD('${DB_ROOT_PASSWORD}'); FLUSH PRIVILEGES;"

step "5/10 nvm + node 18 + yarn"
export NVM_DIR="$HOME/.nvm"
if [ ! -s "$NVM_DIR/nvm.sh" ]; then
  curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh | bash
fi
. "$NVM_DIR/nvm.sh"
nvm install 18
nvm use 18
node -v
npm install -g yarn

step "6/10 uv + python 3.11"
if [ ! -x "$HOME/.local/bin/uv" ]; then
  curl -LsSf https://astral.sh/uv/install.sh | sh
fi
export PATH="$HOME/.local/bin:$PATH"
uv python install 3.11 --default

step "7/10 bench CLI"
uv tool install frappe-bench
export PATH="$HOME/.local/bin:$PATH"
bench --version

step "8/10 bench init (فرع version-15)"
mkdir -p "$HOME/frappe"
cd "$HOME/frappe"
if [ ! -d frappe-bench ]; then
  bench init --frappe-branch version-15 frappe-bench
fi
cd frappe-bench

step "9/10 إنشاء الموقع"
if [ ! -d sites/site1.local ]; then
  bench new-site site1.local --db-root-password "$DB_ROOT_PASSWORD" --admin-password "$ADMIN_PASSWORD"
fi

step "10/10 تثبيت ERPNext على الموقع"
if ! grep -qx erpnext sites/apps.txt 2>/dev/null; then
  bench get-app erpnext --branch version-15
fi
bench --site site1.local install-app erpnext

echo
echo "خلص. شغّل: cd ~/frappe/frappe-bench && bench start"
