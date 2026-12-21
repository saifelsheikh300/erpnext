#!/usr/bin/env bash
# ============================================================================
#  ERPNext v15 + HRMS + easyorders_bridge  —  تثبيت بأمر واحد على Ubuntu في WSL2
#  التشغيل:   bash install-erpnext-wsl.sh
#  ما بيحتاجش git clone للريبو الخاص. التطبيقات العامة بتتجاب من Frappe مباشرة،
#  وتطبيق easyorders_bridge مدمج جوه الملف ده نفسه.
# ============================================================================
if [ -z "${BASH_VERSION:-}" ]; then echo "شغّل الملف بـ bash مش sh:   bash install-erpnext-wsl.sh"; exit 1; fi
set -Eeuo pipefail

STEP="البداية"
trap 'rc=$?; echo; echo "❌ فشل عند: $STEP"; echo "   الأمر اللي فشل: $BASH_COMMAND"; echo "   كود الخروج: $rc"; echo "   شوف الرسالة اللي فوق، وابعت آخر ٢٠ سطر منها."; exit $rc' ERR

say()  { echo; echo "════════════════════════════════════════════════════════"; echo "  $*"; echo "════════════════════════════════════════════════════════"; }
ok()   { echo "  ✔ $*"; }
warn() { echo "  ⚠ $*"; }

SITE="${SITE:-site1.local}"
BENCH_DIR="$HOME/frappe/frappe-bench"
BENCH_BIN="$HOME/.local/bin"

# ---------------------------------------------------------------- 0) فحوصات
say "0/12  فحص الجهاز"

if [ "$(id -u)" -eq 0 ]; then
  echo "متشغّلش السكربت بـ sudo أو كـ root. شغّله بمستخدمك العادي وهو هيطلب الباسورد لوحده."
  exit 1
fi

if grep -qi microsoft /proc/version 2>/dev/null; then ok "شغال جوه WSL"; else warn "مش شايف إن ده WSL — كمّل على مسؤوليتك"; fi

. /etc/os-release 2>/dev/null || true
ok "النظام: ${PRETTY_NAME:-unknown}"

MEM_GB=$(( $(awk '/MemTotal/{print $2}' /proc/meminfo) / 1024 / 1024 ))
if [ "$MEM_GB" -lt 7 ]; then warn "الرام المتاحة هنا ${MEM_GB} جيجا. محتاج 8 على الأقل (و16 مريحة)"; else ok "الرام: ${MEM_GB} جيجا"; fi

FREE_GB=$(df -BG --output=avail "$HOME" | tail -1 | tr -dc '0-9')
if [ "$FREE_GB" -lt 15 ]; then warn "المساحة الفاضية ${FREE_GB} جيجا. محتاج 20 جيجا"; else ok "المساحة الفاضية: ${FREE_GB} جيجا"; fi

if ! curl -fsI --max-time 15 https://github.com >/dev/null 2>&1; then echo "مفيش نت أو GitHub مش متاح. اتأكد من الاتصال وكمّل."; exit 1; fi
ok "النت شغال"

say "هنطلب منك باسورد sudo مرة واحدة"
sudo -v
( while true; do sleep 60; sudo -n true 2>/dev/null || exit; done ) &
SUDO_KEEPALIVE=$!
trap 'kill ${SUDO_KEEPALIVE:-0} 2>/dev/null || true' EXIT

# ------------------------------------------------------------- 1) باسوردات
say "1/12  الباسوردات"
if [ -z "${DB_ROOT_PASSWORD:-}" ]; then
  DB_ROOT_PASSWORD="$(head -c 32 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | cut -c1-20)"
fi
if [ -z "${ADMIN_PASSWORD:-}" ]; then
  ADMIN_PASSWORD="$(head -c 32 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | cut -c1-16)"
fi
ok "اتولّدوا تلقائيًا — هيطلعوا مطبوعين في الآخر. متشغّلش السكربت تاني بنفس الباسوردات إلا لو عارف."

# ------------------------------------------------------- 2) حزم النظام
STEP="2/12 تثبيت حزم النظام (apt)"
say "$STEP"
sudo apt-get update -y
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y \
  git curl ca-certificates build-essential pkg-config \
  mariadb-server mariadb-client libmariadb-dev \
  redis-server cron
ok "الحزم الأساسية اتثبتت (منها cron اللي bench محتاجه)"

# wkhtmltopdf للطباعة PDF — لو مش متاح مش هيوقف التثبيت
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y wkhtmltopdf libxrender1 libxext6 fontconfig \
  || warn "wkhtmltopdf مش اتثبت — الطباعة PDF مش هتشتغل لحد ما تثبته"

# ------------------------------------------------------- 3) تشغيل الخدمات
STEP="3/12 تشغيل MariaDB و Redis و cron"
say "$STEP"
start_svc() {
  if sudo systemctl enable --now "$1" >/dev/null 2>&1; then ok "$1 شغال (systemd)"
  elif sudo service "$1" start >/dev/null 2>&1; then ok "$1 شغال (service)"
  else warn "$1 مشتغلش — هنكمل وهنشوف"; fi
}
start_svc mariadb
start_svc redis-server
start_svc cron
sleep 3

# --------------------------------------------- 4) باسورد root + تنظيف
STEP="4/12 ضبط MariaDB"
say "$STEP"
if [ -d "$BENCH_DIR/sites/$SITE" ]; then
  ok "الموقع موجود بالفعل — مش هلمس إعدادات الداتابيز"
elif mariadb -u root -p"${DB_ROOT_PASSWORD}" -e "SELECT 1" >/dev/null 2>&1; then
  ok "باسورد root شغال بالفعل"
elif sudo mariadb -e "SELECT 1" >/dev/null 2>&1; then
  # المستخدمين المجهولين اللي MariaDB بتنشئهم بيمنعوا bench من الدخول
  sudo mariadb -e "DELETE FROM mysql.user WHERE User=''; DROP DATABASE IF EXISTS test; FLUSH PRIVILEGES;" >/dev/null 2>&1 || true
  sudo mariadb -e "ALTER USER 'root'@'localhost' IDENTIFIED VIA mysql_native_password USING PASSWORD('${DB_ROOT_PASSWORD}'); FLUSH PRIVILEGES;"
  if mariadb -u root -p"${DB_ROOT_PASSWORD}" -e "SELECT 1" >/dev/null 2>&1; then
    ok "باسورد root للداتابيز اتظبط"
  else
    echo "اتظبط الباسورد بس مش قادر أدخل بيه. شغّل السكربت تاني وحدد الباسورد اللي حطيته."
    exit 1
  fi
else
  echo "مش قادر أدخل على MariaDB. جرّب في ترمينال تاني:  sudo mariadb"
  echo "لو دخل، يبقى المستخدم root متظبط بباسورد من قبل — شغّل السكربت بـ:"
  echo "  DB_ROOT_PASSWORD='الباسورد-القديم' bash $0"
  exit 1
fi

# ------------------------------------------------ 5) node 18 + yarn
STEP="5/12 node 18 و yarn"
say "$STEP"
export NVM_DIR="$HOME/.nvm"
if [ ! -s "$NVM_DIR/nvm.sh" ]; then curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh | bash; fi
. "$NVM_DIR/nvm.sh"
nvm install 18 >/dev/null
nvm use 18 >/dev/null
ok "node $(node -v)"
npm install -g yarn >/dev/null 2>&1
ok "yarn $(yarn --version)"

# ------------------------------------------------ 6) uv + python
STEP="6/12 uv و python"
say "$STEP"
if [ ! -x "$BENCH_BIN/uv" ]; then curl -LsSf https://astral.sh/uv/install.sh | sh; fi
export PATH="$BENCH_BIN:$PATH"
ok "uv $(uv --version)"

PYFLAG=""
if ! python3 -c 'import sys; raise SystemExit(0 if sys.version_info >= (3, 11) else 1)' 2>/dev/null; then
  warn "python3 أقدم من 3.11 — هجيب 3.12 بـ uv"
  uv python install 3.12 --default
  PYFLAG="--python $(uv python find 3.12)"
else
  ok "python3 $(python3 -V 2>&1 | cut -d' ' -f2)"
fi

# ------------------------------------------------ 7) bench CLI
STEP="7/12 تثبيت bench"
say "$STEP"
if ! command -v bench >/dev/null 2>&1; then uv tool install frappe-bench; fi
export PATH="$BENCH_BIN:$PATH"
ok "bench $(bench --version)"

# ------------------------------------------------ 8) bench init
STEP="8/12 bench init (فرع version-15)"
say "$STEP"
mkdir -p "$HOME/frappe"
cd "$HOME/frappe"
if [ ! -d frappe-bench ]; then
  BACKUP_FLAG=""
  command -v crontab >/dev/null 2>&1 || BACKUP_FLAG="--no-backups"
  bench init --frappe-branch version-15 $BACKUP_FLAG $PYFLAG frappe-bench
else
  ok "الـ bench موجود بالفعل — مش هعمل init تاني"
fi
cd "$BENCH_DIR"
export PATH="$BENCH_BIN:$PATH"

# ------------------------------------------------ 9) الموقع
STEP="9/12 إنشاء الموقع $SITE"
say "$STEP"
if [ ! -d "sites/$SITE" ]; then
  bench new-site "$SITE" --db-root-password "$DB_ROOT_PASSWORD" --admin-password "$ADMIN_PASSWORD" --set-default
else
  ok "الموقع موجود بالفعل"
fi

# ------------------------------------------------ 10) erpnext + hrms
say "10/12  التطبيقات: erpnext و hrms"
addapp() {
  if ! grep -qx "$1" sites/apps.txt 2>/dev/null; then
    if [ -s sites/apps.txt ] && [ -n "$(tail -c1 sites/apps.txt)" ]; then echo >> sites/apps.txt; fi
    echo "$1" >> sites/apps.txt
  fi
}
installed() { bench --site "$SITE" list-apps 2>/dev/null | cut -d' ' -f1 | grep -qx "$1"; }

for app in erpnext hrms; do
  STEP="10/12  $app"
  if [ ! -d "apps/$app" ]; then
    bench get-app --branch version-15 "https://github.com/frappe/$app"
  else
    ok "$app موجود في apps/"
  fi
  addapp "$app"
  if installed "$app"; then ok "$app مركّب على $SITE"; else bench --site "$SITE" install-app "$app"; ok "$app اتركب"; fi
done

# ------------------------------------------------ 11) easyorders_bridge
STEP="11/12  easyorders_bridge"
say "$STEP"
PAYLOAD_LINE=$(awk '/^__PAYLOAD_BELOW__\r?$/{print NR+1; exit 0}' "$0")
if [ -z "$PAYLOAD_LINE" ]; then echo "الملف ناقص — الجزء المدمج مش موجود. نزّل الملف تاني كامل."; exit 1; fi
rm -rf /tmp/eo_app && mkdir -p /tmp/eo_app
tail -n +"$PAYLOAD_LINE" "$0" | tr -d '\r' | base64 -d | tar xz -C /tmp/eo_app
rm -rf apps/easyorders_bridge
cp -r /tmp/eo_app apps/easyorders_bridge
ok "ملفات التطبيق اتحطت في apps/easyorders_bridge"
uv pip install -e apps/easyorders_bridge --python env/bin/python
addapp easyorders_bridge
if installed easyorders_bridge; then ok "مركّب بالفعل"; else bench --site "$SITE" install-app easyorders_bridge; ok "اتركب"; fi

# ------------------------------------------------ 12) migrate + build
STEP="12/12  migrate + build"
say "$STEP"
bench --site "$SITE" migrate
BUILD_OK="تم"
if ! bench build; then
  BUILD_OK="فشل"
  warn "بناء الواجهة (assets) فشل — غالبًا نقص رام. كل حاجة تانية مركّبة."
  warn "بعد ما تقفل برامج تانية شغّل:  cd ~/frappe/frappe-bench && bench build"
fi
bench --site "$SITE" clear-cache
bench --site "$SITE" enable-scheduler
ok "خلص"

# ------------------------------------------------ سكربت التشغيل اليومي
cat > "$HOME/frappe/start-erpnext.sh" <<'RUNEOF'
#!/usr/bin/env bash
# تشغيل ERPNext بعد ما تقفل الجهاز أو تقفل WSL
set -u
export PATH="$HOME/.local/bin:$PATH"
sudo service mariadb start >/dev/null 2>&1 || sudo systemctl start mariadb >/dev/null 2>&1 || true
sudo service redis-server start >/dev/null 2>&1 || sudo systemctl start redis-server >/dev/null 2>&1 || true
cd "$HOME/frappe/frappe-bench" || exit 1
echo "افتح المتصفح على  http://localhost:8000"
echo "(سيب الشباك ده مفتوح — لو قفلته الموقع بيقف)"
exec bench start
RUNEOF
chmod +x "$HOME/frappe/start-erpnext.sh"

say "التطبيقات المركّبة"
bench --site "$SITE" list-apps || true
echo
echo "فحص easyorders_bridge:"
bench --site "$SITE" execute easyorders_bridge.api.check_install || true

echo
echo "════════════════════════════════════════════════════════"
echo "  خلص التثبيت"
echo "════════════════════════════════════════════════════════"
echo
echo "  افتح من متصفح ويندوز:   http://localhost:8000"
echo "  المستخدم:               Administrator"
echo "  الباسورد:               $ADMIN_PASSWORD"
echo
echo "  باسورد root للداتابيز (احفظه في مكان آمن): $DB_ROOT_PASSWORD"
echo
echo "  أول مرة بس:   bash ~/frappe/start-erpnext.sh"
echo "  بعد كده كل مرة: نفس الأمر — وسيب الشباك مفتوح"
echo
echo "  بناء الواجهة:            $BUILD_OK"
echo "  EasyOrders:   /app/easyorders-settings"
echo "  الموظفين:     /app/employee"
echo "════════════════════════════════════════════════════════"

exit 0
__PAYLOAD_BELOW__
H4sIAAAAAAAAA+w8a2/cRpL+qvkVfQxwGCUSNQ89bgervZOtcSJEawuSfLmDT2A4ZGtEi0MyJEfyrOHFxu8z8iXA/YG9YM+OENtQbK/h+yWcr/tLrqq6m8PhPDTyQ7lgxTjisB9V1VXd1VXVD33uwkd/SvAsLSzgu7y0UMq+1XOhvFAtVyqL5cri/IVSuVxaql5gCx+ftAsX2lFshoxdiEzPbvg3R5Y7Kf9X+uhzQScI/RvcivXYb7kfAwcKeHF+fpT8ywsLefnPl8qlC6z0MYjJP3/n8r8uhb9T8MwWZ8tM42bU8UObh5HRCB27ybWC2Y73/DCC3OsFBs8tpgpvmc6uNsN4y3Rc/I7g+1/4TbMVuFy3/JZ2u7BTsHlkhU4QO76HZeqA4CohYAJBjUWxH3Lmy0QOFTmLTJdHzPatdot7cTSDhax91vQhtWHCr9hn8R4XdbVCyL9pOyGPZoMOEEuIfrdc1ctlzDJtQe5mfWX193W9ZWsFuwNtcCxsk3YAaIE4DUkNuGdzz3J4r7mfMG03NIOA/3G5vKCX9JIGSWsedBzX5TaDjsFapmc24XejA+R71p4OzS5cb7Qd156NOlHMWzsphYRy13Viw8JWI5XzM7+dB+yiPDYOiEB601I6ZZmBowHY2PddXaCx+cFslmbECt+u39GzyboZgIQDAAxUEgE7Ck7Y3t3dKbiOx2dd7jXjPcgF/VuAUdHk8axkDRITdKrIzUw9HaoB3Ii70IOoWZehM2h1/PMV/lnDP9c28O9F/LN57TI002l62HAsfxE0AeWWyv8k3pUqvX9TmidQ5VKZ3vOlCr0X5PfSPL0vz5fUuyrfC/ReqlD5r8q/KQPGuBM4XnO25dttVwmAJKpDDrBnFcnKNmzXD1smNO2bth/z2SjuuNR/bL/dcKGzOcjYuJcemw3oUb4VxSHisXybzwoQkBuHbV74pcf5qEefS8fER8Nxkv6vLi719P8C6v9KdfFc/5/J8wkb0PeFQnKUvEmedh9377DLNExY8jr53+7j5JhhcnKcPE3esPrmxhV+M8ak+1DjJ8jtqfZaoTDLoOjL5Kh7B0rcY4e8sef7+xFLnnTvpTWKyZvuveQpg48XUPxF8h2DHMDV/R6xPcPCyY9UR5ScZt1HUPAoeda9A/R173cfiNwjSL8DOW91gfktZN1jWzSLEE0s+aH7SCaseQe+Y3FA/wxIfCog/CV5CwQ8SV5MZ8ASUqCKsL6B3KeAlXIQwWNAAdnUou4j+oVJ8BNLvO4+6H6r8v/Etr681kfbhtnBqY3VvTjsMChyD3jwbfKWQf6D5IXA8oRYCO/ufUZ8e5KhC2EBPd3/BIKxLuBVzZeQBK+fJz8D/Q8YkZGZf4G0t4joh+5j5PVx9y7wOlOeOAaFXnXvYkNfAPzj7mPEQP3gZfITNhbzkGCg9c9sZWONASGP2dcZPOt+82sd+hXJCdEg3YpLKdtr7GsLhqPfcv5gorEQza1d2dpeWV8H5fS1AEoVjqnVj0go1MA7yUvgDuU9B0Cvkbq+dgqCturb1zYQlv7/Vh2f+aPPDYz/D+4Rnt7/m1+AKeHc/zuDZ5j8fbT39aDzoXCMn//L+H9G/mWQ/2JlfvF8/j+LR9O0qysgblbRS0z4eVL7MrRi2a7rH7JDBwpsfHmpDjo8o1VThwazWHGrsrA4zaAiemUWqG+c20JuQxHwDtBLslwH0yxIhLdjulFBFo99cHkYv2ntmV6T62wb0tCeZtEe4M8CDMCDQSTa6srWFxevrmyuzn5xdWtbKyCRfjtG1xRscKqz50cx+I1++sGciJks4nEMRSK263DXZh2/DVDBR2O7od/CsuAGHnDXD8BmCPwQ3DzmgLcHXiTzd6H+gem2OdgzrNnmUQQ8WQVKa2wvjoOoNjeXVo5msQl6b4DppjOHPMbGW8RkmI0KIIJCwWkhJnBsI744r772zGjPdRrqM+LAuThKCyP/eQQJRLd0aNqx40ZMljBt24h9wzZjPsM8/5B+xU4LbDyqMzD2dSkiWX/76pf1K0b9yurG1bUr2zPMuBH5nuGHRmgewldkHnCDRBeNgtdHTq/v1MPQD2cYeJiGksYMc/1moQAT/nbduLRy6Yu6sbFZv7z2b/1BiRppJwNGbcxrmiy+vb1ubNUvXb2yugWlF0ulQuET6kORBYKISP6CIOZxboOwQpKm6MfUNcnwgK8ZJvqgzJzBXACG5ecOQwd6SRCCG2nF0H38UEUgrH0WtCNw+1frl1eurW8bW5eubtSRcqxoSERUX31QRopWfKagRUn1Cf0DuuQuC/YtSDSdsDhdK0yBa+5ADw4Bi+g2ejt0I3OXG43FefD7YfgWZZfRSUhGoxPzqFitTE/rIbqqQbGhLWvTus2psGZGluNo04UpYIGL0QB0bouFqamR8GUP1aM9E0Z/UZGky2wFEVA4TeiqxWkAPtWHHL8H8MM/ILsdekxBJLEImiQzlLLiBpBVVL1o+YrvQV8nuS/3CQNZBkPtIgZS+jTKtc116gL7nAeUQeos5a6SsgXoMTSj43idkj1aDLpCYSrVKcs99QIVsx28CK1ydmEYxmkROdwMxwbipkLTiXh+kBQ1MMzfKNXp2MLMBbscjW4yiVP7Gf4/ylTXtSEIe1xDmSLrRmOGjCmBHR0SsrXBJXgNjsUz6ZKR0/MEyLgDCcUUNrJ0OmOw91GoM00ABm8C/I2XOX/kCNKOwH5/yPoVPDpg5PxgkTvY/OSVgI5w0BN7AA6BAA0UPofkh9KNQ18B/LaUZvCdyI/BPPK0und7HtsdrJZS/hzbnPyoI1zqlGI2A745GUnrfekgdm3ODJy5Fgd+2IMGlg6ZulBjqlNpveGc6emAIjPkoZOh0iO82VEtR2WxvAhF5CxgmdYeL07rQGFxiEb9jBGomczw4jeXB3QpwAvM0Gxhr74FHABlFgU4agwMm2k1puG41WYwK+3JkDzYvWdE7R6XtBrLflI+DVqsjm+RglRiClFLaAChkTIIstLfQ7INIQEkFI0TJPR2gZRZVniDQ0IpKG0uM4QwE/SaHaGhAVkkwLm0sob6RcGm12dssFCq11SJf9bw7z9q+g3f8YrardvLt25rMvxY3OedmXSWF1OpThHJItBXJDNkGnQdCH9ZAyVLqorqCAvF8ZgQnw6TSStC5StU567jOdFeEZml9CUyWP7mOPizv41MAF+Vz6pbqVnr0nqTyhWNR6DHlLYd9mFSsyLW78TKUkzl8J56lUgdo0azauYYNMRfBzRYjd26zTLs58JIGeABjXBtutc1qLGQSJqWDJMx2vw4+QnDNEyY3aBdngDu1zXUVaB2QKkRNIq8ECxS4zSegQf9w7vPBqA0vTl2wPdIVhXHUSqiVkLpgNZ8hX/eAu8eYVCLIkOoHI+6D2HaAc2JsapnGJrrPtQZKdwXyQ8yYkMBw15QjaavXsPAAHA59OpxhKMq6ri+aStd1AxNUC1KEfW5Lsap1JL8Eko1Www7GTgG0SFo72KuGIxL5JoBLgsXA+MyuDMwHJUWQtUEr55WUhyHjFTrDtGKH3BOEepO6WzgW6pKAvCFinnjHm37ZcnkGYZeArhTy9USSAncBhPqZ83/ooIL2WC4o7GgXW3HDb/t2YL1ghoa/ZQAujMAJRcv5xBDFrpOZNK3o2UFVxffhuJiOvc0fLuzfAv0XE3quUG1h/Qqpcegx0Mu+wcwxk3LAo9N0nSbiCJlp2lYKsXs7zMOwmSoZREUSrU3dDLFTrCdRqicuzD+X9SymoboxaGrET3aNAo8l5jVQKLAME5NC0Ml65oR9J7K7tnWmH4eCf37fobF/2Iz2o/OLP5Xqiz0xX+rFP9brJzH/87iAaNrC2ZgXBe3GUx0+7VcSINsNkyyTcftSGMOakhHuNBvsI2MRFmg+EcFndIyNMPKjR4TBZSGxI9EoAQIN2D6jDsGAStKE3UDG8Rh+u0wnB2gXWbMWv4BtD1yPEuYrq4ZgZJvezPMd0HnQtsc8AeEeZoxR0e49mkkAnwFs6H2h6SJRBnRRP6C1MSl0RYetQKtX2gvt4vCXopavNUAphQJkr66trn97+C0bdO0cH1HUCNqInYnwvilCQ0sUuL10s4Mo2AQEaFQXEeeqGCM8CaISzihYpEdmOmdloN7GlCcvZa2zJsGzbZGwME4aHtER7kEzcL2crTZ4LcCSBNVCvV6jYDuICVx2MHXlGgW8YoqCCGmdXGSk5ZjFPJWngszrL+kpOGzZVbGT8lhu4EblAAzcnlK2HGsrsw5ZkYYjq71Vwh9YVpRFWX25A0f8luBIIPo34Vhw1VGyHd5yEEOhu1baLoua2tA6kAubq9aThshcoWlgiYJ0DUt0lpgzZhNgJJf5xXLxMmRWAZOXuFa6UOwzXE9HSNHkAO2e/dxJtRBi7tqqf0nXMjGuAfhmR7FNtl9BYPl2CM9Yez57YhjRA06CI2+k0dOfuD0xgcVSbNF1IPfDHDtwTCzSwsyz4lENuLuqYeWGTYdz2g5Xht6/nJlnn3KFks0AmRtEACA3DOyZmIxYzcNYcEvrb/f9xk2/9M2jTOc/6uVxYH1v8X58/n/LB7o0Ma4nZ+QHTux2OWWcWcuZvKDdsN1QAGE6YZQSh696/O3s79Tm4dqag3G8dQGT3A6BYDRm0op23UsLtxaDYaihis+m2JBEqbcIIjge3bgUZswbQOLZDYCzvEw8IAg3Af4CVuVu05Z/QD3ng6CgpQVSS+aD1QW9Ms+NCSOaPqZSQ2nSNpXodCTmI17VzOBetw6aHBCJaIb2haBXufA5FDsD9JqIuxh7sYwx8J8zkMMVgwKTRezITjqYhZyCYjBCQiGBGYKt7GNPbNvG+39IW1MCe+nzQrBARXUfIIMAmOqvMCkWq0Jo7FnQ/q79EHmwXh7S8fmfToHsD4V/wGS60PaJ92TnImn7Yi2TWliAnJ9r4kAEOgoGINTFTJoRzLoc99vQsdfDZ0DbAwf1aWwKzTacYyBQRHS7KuJ3UAmbKULz+D2S24cmu4+/gz9dpP4BvAO93w3hXLJ9dtkQLaDGbESjyhgOFiZ1fVrm2uQ7ETA1hhDqp4tehXaGMYNJbksXdh3aORaczeiuSblGDbmGNRW/UaEzNBypE9Wjfi3yqN9oMfmDRMjv06LYnM0dkH2bhsj9ZEYg7KUkZbSG2BN4WiPIhiR2So3TqhxAyv80lr11/MMm/8DM4aRD4bWzfiD4Dhh/i9Vlpby8//Suf9/Ns/1IORGC5wM14g6nrUD43ZDiB83j4CedjypWEDN4FR+6Lgua6AC4hYofBt+7+KCjlQ2UA0+Wk4zNGN0Ca5jqPn9ENCMNwL+L82+X/0zbPx/6B2hp9r/ieUqJQwDnu//PINnMvkbMP06sWG8m1N4kv4flH+leq7/z+aZTP5S+b6jHjjd+F8C+ZeXqvPn4/8sntPJP5ND0cmWGUzQJ04n/0WQ/8LS4uK5/M/ieX/5D0nLTRMn6f9yNv6H8q9Wqkvn+v9MnuyCHVnpujpxrdbYVCysUChYrgkOey9whWsXvzeDoiqCsXTcMHNulv9qno8z/nGfUA/HCeO/ujRfzY//pUr1fPyfxXOrgLui6LQlRkt3Zgq0l87HNQGM9dERmVq6FKlhvhVyCrlhPrpqs+XKbKXMypVaqQT/dCFWKio7DpYEJbGNPzGZ206Ma3xGM6SdeWVK9JqOR0XXPM9fvUglCb84MkHRXMa0PmL6AuDyvATu9stnHZihY3pDs6L9tkjDQLQh1jKNb+JOLtEwY5GC1yo4XhNAcdCQMfesjrHPs8XFJq4C20lbEEnib+GFEiJJcbi/OTJTMW3d8fZluuMZrgPADxx+KFlG+BrcxZK9A8eyvB8oqao1ZkwN+Td2r3bbc75pI6IyfN6eGU7gaAbniF01Y3MyYjOLQRsCJFtbzVHYT1F28xu29iWdAX6YPGHdb5MnyV9xtRqPNz9Su3of4AFzhvyAsg9ZUWxgfZC8TJ4nP07jargsei+7Cq7OpevZ9g1hRK47jWbEsCb/q6iMTZ6M7aqHvjO/t768lnIXjyN5bucEoQ8bCzn0l11fDolsN/xv4O8xngm/TyKhTQh4yvwoOXpXEowUTb75dJZtBAli68MpcY4b26O5v+fYNveG8H1DgGNrPXDsyxTcqRghdMoQOrZapuuybVy7HMGI58mb5IdROKWWwhtNbhqHvGHgAcvI2PVDI+JmaO1BwRKWcEEV9eYIsBVxC7M9wRygihoNRKqt2C08fhCHZiwapIlrWXKDRK4wY77iQyYXNRoD05Py/UOPZochoAMetpwoUtNbyl+awnhPYmIDeu+b1p4znzfRFO59B6HjZT6Rqdmv/sKhLxq3RfcAAdV4VZASZbRnhhm8dO4vJxrc+WWQyBFKyvg0S02O2mp965JIxi3zQlaF2+ON8fe3/06ODZ46/lfF8uf231k87yx/tS3qQ8d/FiEd/lTO4z9n8ry//Iekncr/Ky9Wl6r98q9W4d/5+D+LZ5j/9wv7d3L7p/Cnogb4Rp4n1oZFkjqlKb4GT2+K9N7Br+ynOr1VoHk6c/BKFEqRyW/xYfS6uEiHyTUeIKvvbJFEILaTZpLye1dlI/FIZEoqHWwDc0kch6UkeXdWH/kqLW0xsCq9LVGktFIn2fJbgelJH9Vqh7jNWH4dggFCW6Ckdxs6FidnQhUWNxSAKP12oNofgp3ih51UBL4RtRu4DU/Uwa3mbo8aA4/kUZqixsY9tn7bi3sJgbgNS57ZlS2I9pwA92X1F4eWij1fguJ0S71sdX43eqYSnpM6haNu812z7dI+u9JQjzDTVXNm+SU8IpG3yPGMZ/K2+3333jjPb7DP501+uVXiIgzUARzy1rCj5DX+yl+FlcObaaC6vgQPEmKHn5V3lng8ppOHgRnGHl5qgjsn5w7KmrKc+x3zzE0B4vwoGeV4LZjOlNfOkp/R6cZN6sIP/wuSLNz37K1dd8SFYUzePde9i4f6h7rmfWN/Am/8Ih6/vra5fqqYwwQ3H0zr7KR7DaChp77ZgP3tT/+FftwLdfOc4vG7XnDwEM8dI0Of4E10Q1k6QrFOwNyV7D0QAx2uj6cn0V9j3DcsxzZ0fSiR/Vp+AtouiXs0BkIveVk/pTsG8TwFnaZ4BZL+PjnWZUBJ9W2hj0UnprF9hGegWe8uQlVQXX44rhEZ5Z5ryIY8hDyiMVui4nhGo074Ge8Q7N1iSFx/Bp0qPZgNlG72tpSup3c10kV/GGBLT4v0bogU1xvS7YHf6vLOQuLEsYjL1dg7HFwe4NHAZD2BrDNNWRunb3PTfl6R+267pXTtOCjDjYUctIu0UXhQZ6s7NUcp6j5Uw+yPSfE8p3jcMeufJsZhGzBsJuydK1SPbWfqTRrxGrScJsS5KSq+E9KhttmkMUd1A+ldoc8ei4sRZGj5lIT0mYMT9PMtulEjE0CfDM2gnTl5ZFFMJerGB7x3SE6K92lqglnyZGIGNBRaAmQhIOt6cf3vcve7MqmcxQWw6e2q8oYkqZKLeMYeLQ0V4s/NxuIK1u7D6aEaeYi9PWEH/ErUnEgnpwTmjSakFxsI86C6jKg3ReavNc3d/5SbcIARSvOTgSeUPl2XmloX43lwiolfNT5rWE3Y5fO+y2ktXpqkjuQttEfK2sHLfZFrkDTa8M1cETyMD60RS3NbdOv5gIX/gC536SdpcEUug/M/vL4ricdapLkJp+fTjV427B+zr8Qdv4MEXZLARnKp/vnGUNsl60tOSgWNvaFUKGhjmt3vr06IUp6NfTCI8qsU3BicOad4AqTouyT/A2jlgdofoC+8xWl+kIINBM7WEfg4aQ/64ZOQcR8sN3RV3ipCBO+fJH8exn2Bgn1OKMYaINkAwMQygLHwBh2mQdTbKcCRHXCEw0nTBoC+g7dfQ8u+y409NVuIK7dxXRK0H8wNaM0+kg4pXqANBUDtgqNElusz9NFROz+VK8h3R/lIfZGPSWIACvoAnUd0kzX2msf/1963frdxXHnuV+KvqLTjcWMMgCCpRwwZytASbWssixqRTiar1Wk3gSYJCy+jAVFcmefEL9nx7Dm7nrOf9svuJpNxotjJceIkk5lv+Suor/lL9v7uraqufuBBSZaTDZFYBKqr63Hr1q1b9/nwn44/mw6J+hRIWCCoNAeO1hpyyf53jtFtgodntd4S5YnZlw9w584OkV/QnpsAtEBWRwG3jdGCHH+OQ/Y3xbed2cKhhUD42ZTxFcVHfyB15xzFzmnhnME8QcSvP/4dT1COY0zwN+aGPiNee/H0M7KvRTaPO7DZXeZ31rruayo20YCm4hNYsAcIG0AoQyfHe+4IBBkcrsoaU3zIg/uMRR2zh6uRiPbYR7iaojtwlT+fCrkiIeECjEl+9Jc250kAUkD/ivbs/SximNCYHwhifIirFIst3s2+ZOIpODftWYYmhVLPEyMKd78oQmS5sUSeeiJOrCjrwIlJus5KIDkHirISAOQ/cntxloYp4HuSGyCbuEA3ias2DRKgomNRcPC+GKlIO+8ytmSSJRSuVEb2vBjxcruampthBtTqhbLoYrF3ZkRX+vm73E8Qf5BPQDoVkQwCZmQ4QfLBQeYijZWvn1hirTN9zOrhG7eDYTUWzEn6e11jtPHnZRdj3bQrp3Yxj2UX89fy+br0/24fc+x/Vs6vrmT0/6tnzp091f8/jY+J1dbhUJS1Qd8vJieIH6Glsv7uqFfm8B/0pYYUA3I3DSQIhh8E/gxBc7mi/LJqXuQGknDV3a5/T4e0AmfXKApsAk1BXvS9xM1E0X+NGpxqzS0JdICshuJB/Yztf39CPEAyxz/98F89HU3L6B8aKgluakdKj6mAo3/SOczBVHX0Td2Heucdde/ogtQ1HjXxHpNEPbelJY6lo0fzAJcVYtl17zaalzxOxQ6l8/dTRE43R3SSmIqFXXxMS0h4o6RsqHv1I1q2mzLemt2hUR8Drd+yvdKJh2QUgxGLhKPIwHTpqCyT4Tip+pf8O3PdC5kbHvGPiRd8zOVP+K2gPziYuvpzVjK7OnrkOloaIKfElL4GCPrFK12u6bhyAs5pwEJBXjWU7KEDgv/goDYYRrT15mvKQK3oaIO+DPkNg51uSPcA3RE6POH+/3ro/4n8/1ZWzpzL0v+z9VP/v6fymR6+c5434Pc3Xnp1c/O14Pr69qsIwjUfd7VGwSvwJDQHTcqVENEE74TdDpLW+HHU3eVYfRwKsLtbM1YJHGBJIq+P/NSTsuwWHbDf2LdIoH5DAxB46cDGOjdmIcpVl+s45rCjSdpwBpIK1G0G40sYSz0it8q0UXGM7+6ASBcyFXmIi1L8PiI8T5+Cq/ROpiG6H5+jtts+REtyH9QaGrHfE6X+9PjLci01OycY4xIXOHqhJFyp5CZAYEckYymr55WLHqes9p/t5/Hp/5O2/z8P+/+VU/vfp/N55PXnP4sFBDl5/I+za/XT/I9P5fOY658tKCQC8+M/nMns/5XVtZXT/f80Po8V/4H/PY3+8Jf8edL7P+35I585+//M+bMr2f1/9tT/7+l8Fov/kF1mbZz4jXsKFQ8r9aA/QaYE7QLi+H8YTXJRmU4bJ+8klmlSYH5J6ql0EUONi4y5jvyCqSUysY5D7QHDqizEw0Qkat0wXRujeNGoEdOm/iRCMvCffEAG+XXSkBEO/KfqIueFtvjy4Xsmv/sUy5UTW9hOU1TOBVgHcbVpNcNRO9jtdMeMjbkRa22mM+YTjrAAPWeO9KRjeqTgCPntsajtxSfsJ/PIPWc34aNbh6ZsmGYpm/PbfBFzu8WsPx0CeAIg5KlMFvqHyH3dUicLGjNroEVAWHS4KQp4EsvQTx5+MN028RFs3F3CmzXQSFuvpsfyU5hOMoROasBfQN1PFruE+v01u2bdX8SQPtW3nCInso/QFqFfHP8bG0o/hoHEn1+gEGvW/SjWEH8F1g6Pyf8vFBj4xPK/1fNn6udO+f+n8Xnk9e8O9hYNB3xy+d8ZVD+V/z2Fz2Otf/pn4d0fnzn7/+zaWib+71r93PlT+d9T+cy7/29sVq9uvlKt/YA+tWrtGf78Odz9wT3R0vV0SApRetpgHJywyLmhOwmGcxKCtOggl6IvW5zc8QsDQJosx/JLW4zoR9Z0FReaHTrCNafm6cTMnNrYlDjZjheLUHGNDWLyvjopQM3mQxe5LsC6+qSh/NKrM8uR7nEu3cbQDMb2H+WvEFf6nKPxv/SdbI0nmUQGp74ewQEgzJfIEw4ui+CPKmt5dXv7+knh8iiiqPmgKGLiTzCq4n38Td/hC8jI/Ev8wtf1aXNedHQni3pph+VEt6yePLplimAu0NtGuv6i3biU+GR+7l/CU8TxV114Yo/gqYB+ZropTBeQOefJiZ0v4M4ES6C8n3QGezPHVC5URjsn0bgh7+SR9e+3Nq+dePe4h+LCA5CXTjYCK+0IUi4Rf2nij6uDvb8c4cdUaUeKhTl17niSn8e6/y2YFupk8h/kfzlPl8LT+9/T+DzJ+/80LJhv/7Oatf9bO3O6/k/l81j2P3S6nFr//GV/iva/RFJ6cgngZ+//lXNn1lbT8b+paPXU/++pfDyPr/wmehaxs5xe2mEhbfxO5d9ZKddKJUn5re8CqhWORnTvUG+aqI8sFGyol4gpjkbqRQ5mpiSGnOIQaxffrKlt6oN/lKArjdWgH6n9wWTE/hOdmFrvRwdRO8l3rX0P5aULKkwXqIPB6HZcGtDVt6LigXmos8XG0agTdjuxaS9Uu51uBD+I28p3ZjqK7lBjMSfhlhTcnT5hR7cbSmLafeooVPEQgEp3TyOeoPnxQacVAUZEFeOGdRdpR3ei7mCI4KlEXeNasuVqYWe5hWEPx/GyBmlc67VLtC6lkqbAkKub72CF7QPzQspvh10xDPGGl954EMCDpqJaxLFXFJw02lrsV1H9wYH9Jc3kfXcAKNsiQBegpDStemoAfmnp8sbL629c3Q5eWt/aCN64cbVSWkqATni1gXtyupBQKV9qSjAB431AP4nzqJTKpdL25msb14KNa5evb165tg2PpFkRbdmDblniC5ZubPzDGxtb28H2ldc3Nt/Au2t13d6NjZdvbGy9GlzdvPQa2kymW+WXqxoR4NQEfyXje+SbETavEW7jcDQF1Ir9SrvNnY1fhpPteDLqK/t+4udElbOgLNdGdJXrDH0PLkkyAglj2IklkiE1YZuqqF442qMrLW3oCd2Vmmcxrs6ueE+Z/rJhEOH5owf1ctiNIztEF5H8qa+X1YtNFw19F+P8Mo1JDyY9NjMbdOIGoHxkuGanaSPH8vxCog6qAAF9j4O8aOrYaauHH2cCDRbF4MtExRHXXHaryo4CoxzqUIJ+JtKm4lERKEEdiAA1Gfzl2eOFmxZH7nn4yfFXKbKL2KzHvzv+d5rOH39REHD0j//hxPtIzQcRUn6i0yUhgHASjxHRLqkjRBLkKFM1D85pPM3paCgz0BE+C9cW/mcWRCMinWHb2RqPAzyNVUEc3omkauwPw0P0UFE51CIiLLE1Q03nw358QIfaoM9nkkU3CQiCFOU10O1FUZLqU42C0po7F6qiR4gJZ+ap66fipWZfSAdTpTfM5uygKg4FP1U/eeyV2Stx7Vy9Lv1kN7eavbVpiwz67biZtCi4kerORjtlvEAvpiQ7kaRmQSscxNQ2kYptmmtH6sqUdrshoVJnr4+2HVkYvbQ9mkQFlYj9QY1UBeCTg6JUpDFtJp4zolXAdLWiZHcTCt0A+8M45u7gigKnoAjsoZLTG9ySMFioi3eGYWd0IiRkjsge6n6XXevDXtTMn38V7nUwGTdXVusM6oJNakgcT8q6w86hBhpuDl0wmDxls2cCBE/b7XY0qfrS43SSb8lnislDSKl3tY4RLrUcU/ATE41BqKkN75UmoOJRq3GQJsVhCCT+bmBE19mQx6iRRDdvFBxcqTo6Um1jGsAyMcanAEyaTA+lkQYeqhzRf+PRoV45Ea9zRAzNvw4H8dhP82MV5mKbltYaTMqwXoCTDCppTWsQNsxYVRgrqsO9E/Pne4k+V3kSSdwwZRVltEvN7HBYO9OEhzW1VS4XoYRFB2QOfI8X80s+CRGkLhuvq6HuHXkcRCUc2yaJGIYEmABzDwajYBQeJAEpSjJ8BrmjksbPzCxQNm0ieOYof5s2WIX85sySFXehWHnSxMikXYaD56nObhLSZHBbRYQP7ICOmowYqe1kK87ZTBwUIx3MhHbR7xSr6X+V7B/DTfgIrKEQp5LVUv+ELAUfEg+GwPqfF+25mgW6xPbg8eqDjBVw4ljPIHJWqAhMggU8T/4nxSUwwFTCoWhGonBlCSZ6e+jzwPaG6j4fwYzj3wu7k4gB5VS+51FjnhO6pDaO7o55Fl75ZmO1Xq/fOrLHC+8NX0zyK0T+x/v4dxT2zOnCI+Q1l98ZJa8uzRxJNJTRISJznqmvNHHM6YNpk+7pEAUgwEqFbtB7exH1qm/Vmg3id1W4OyZOyTBOGpVPdDJJgIHchQrBBTDN0tJ+FDJKCUH1UgIIkFQtgvDohanXCMZsDlU/ZCMaukJ3EQ6HmlgG5LD5jpjdsHDEbR+bAJDCsulh3PQuDYjn6I+rbBdwC7fFXGvcUmYFUm1kdeloJlO/5GBXnvYajCjZYDq8zQmC/FejhvzhEiB2E4OrtSe9YezbeZbVtFkLcWBMYfIjg2/qv1w2hb5rOnICEj+FRDKip+iimaGrpG7a4fOjLOpnfjv00JwLhu496aOh5HAD004HPfP0xM28s9Ne5AiYDpn02WAO6dJCEJt7gGRuFwlRBqnnMmObUdZEjpoFiNwGnamoZlMRWWLe0qVTc6+VhtNmeuYS58IdYzEsv2USknpy/LKE1hFh8VASesu8mGDedCBcBBDqDbMA2TtOCswlBC8D4ITrkRqccvoEh2PJBihLt5NavCln1hodWSUzSzkZnABqmm5IczdQp7qOOl7RzjMCQyEK6U3G3IOdhR5YRfHwBfhzeCR8aTockx1uk6/JTgHP1lJADXp352DtNILpUjqynxFTtpi+VPmTCLlYqOgbAzoctxn09F7Z2AaHuyzix2Vnvexbej+JcYRZfOkD93SpBw8h+wokwONI/uW7SBOWHXdg8VLMKhSMDETq+ubWNhMoZ3zL4ouUGyWqJVvoHrss0dkrA/H0hcgO6GgxOmQ4stjAUlNDZ6ZSUARaGb0L22VtS5kfvHKHrms1dNtH7ijSLpyPOg7dSnWx8WTcRlPjesbkWo+N3KB12yKi+0mQUud795O879QdHTtNTydAjz3R+4I0gg/z8JS6xZ8j5h/oS8IuTEdq3UMKrZNey5anlT8az3WFDKbvdvptm6l+5xDZ0336T3Ow0DyxyOS5WOlK6mB/QAPceu0NMDnR3bA17h6q8T79YFpgtrpwr8nB7eI/z4PR38xEH9c86ntet4McATCIgsmaNnn1aFjvvPPt6O133nGmjbEeMUYvjQYHcZayg1+TGd+8lcCTKt6s3+IzGO8kEDe7/60JfBKx5qnVbEdd3GuSfPYzbgmAILOCWGh+kebAf4VDThrBsYSaN72kjFnZ5Oc8KuIgxHKnD9PrwehwWeZRiCEpomKO5AXohkDVdmGR6ZvWzD6dT5H+H56rT077P0//v7ZaX3Hj/65B/7+ycur/81Q+oIjYhWHf1VoxPihieQa41nN6ImMWJELn21E0ZJlzj+jCocQqjIa1UgnkVUcIVLCnVZAls0pdN+q/SdzXYEJ8OO3aN8sXnEedMQIMivqfCCzUyyU8tRYIFbUTtcJJLOJu9sew9gcH+yH92A/7e1E7ETuz5YB0VzuRUt4+rSKspU3fmNHMF4TNzKnf2+Ehbh7dcVrZXlHjAT16Mjp3U1GkvIsq5vOq9SvbG68Hr69fDy5vXtr+wfUNKtq8cXnjRqasSAO/NNwnVAjGYafL6vhn1BazHrQ0HdhOdFr7zlL3B6o7oKUaqf1Btx0LM0KHfDRKKhEa3olG8FOplW5sXN1Y39q4HGxtr2+/sbWxJUIfnUyG/aAht8aBkvqBJBqARkDHVAd2K/qZXITptqjv1Z58DTp9cA57hDOxU8xNGvaCUKxNy5Hm17Gaw05rhkKHEDqZPvBT7MoVNaEmQ2BFWTZUOG7t07Az2y4nOZun33biduqDVhgwXc8MvEibbDTfkpbhV8e/UJK/RKs3JBmv3rJtVotYjQmCjFDln6uH902GPWiFcRmaqmhybSr4T7XoauMon74jyicZQVMjfa3gEpUIrLmoUFStJ5sOt/35w0/hAmSCzUgaJcUZRn4IK4DCu1cJN+SQE7ckgVHbOzywOxD08pW1aD8tLd0r9KJq2GWSsNI3xcS/kgvMkQsOkoS4yYWSucVNhXHQ7rTGLAsx11UAy0wAGKq/11JtMxAFYQNdwTcV8bwiY2YhujUlteBgm5FBy881jXlUinssi5gvnkBBq+dC/40OBfYVu0fKiSaxuKVSKTUm2YEBbzQbX8a3w090ubIDpQWmAbPelA1/SXY3drST608tq1SyP21v19Enbo2e7sIwjuXrYk124o2v0wLO3NgcnP8zE5z/K5Ni57FMWWxevsV7TmXvSecse8zBmLSEJ4CCTkp4so4hyu7E45lbvnDHz9zw+krS9vgeSNt+znbnLZ3Z0QIUOzrsZ/Mjv6GfYYPMmH6ZA2ov7PQbao/OTIVA+ozIduuMwWsR0oZdMGq4Kkcj4q/slsls9ny/stuLxwOg9kRaaZeTf0OY6ObqLBXQl350IPRFJJZ27+pN4bapi9xKJv9hU0vktO9XYB5Y2mBfGY/Cfiz+88zZ0avM1umN2dPi6tS4Gw4Vqhm+JPc29njQ2SV2JIpBXBL+28m5mUf42W8Sf90FS+Tms0zaSEpnt2KMZag6GhvBKa2iVma/NBwE/QFQd2Mzd74LvutIcUYJUNCcAzgWEoyiXji6LZIW9wR/5t6R+tMP/2fumC7qp5LdchkdxDjqBa2wtY/FgSQdFJtgCNvg1JvIvGXEMhymnl8UPMYVpHsnCmyZjxYqKmmcz5vBgbUNsTWJJNjvYhvw9hjugXSf4Eak97cnYX/coQdisLWi7TjEbzFdlReZ6kmVJJlqo4CSG1uPWZiMYd/0UmjMkh6LyAmuY4f22wZWFUiqAGKT7Q67uJtaKZsHr4WI+GXZU6awkXB3duTZxHkzOD4xTMjEFETGT8naB02C4gTJlrHVqfXkOQce/IKzsUyxmkwME8yorGFBFiK8FOPwbiSovCRpSjy6zY72ImshtN4aTziMGT/UMwz2xfFyKgh09UyKvS0Dc2wTJ+mcrk1jCcIepwlsWIBLZhPDLLY7MbefXzUqHoIc6gpm3czvBltWTKUTUJkf2pcDaOCV9wrCuKltDuNWnv2+fVOPv2I75lEbyM81+9MqdvtCpx9Ho7Fju6FPnMsTUfFHG2BJrS3HM2qdMJPORXZNoD9ylLRpN6udaHyAPDzwd2ghRSCfzjhhpROcpPPZigK+Qi3MVWQ5iJI17zEdO2Z5OeadheKmolXSibLSIqKTGzcFSCnyRT/WopHZa0SenV+Q6y/UlIsWTB/hUqQ1gk2Pzgc+I+7/8+OcEZX03YBJagH8m8Uvi7Y6Ha+hmfAFUpCuxdflVJ9aTZC+qVjboJnQpUXJ3VYN+5RDrbKtXCuYITWQmWNhdQFqurIBdPKCXFPTtfTV1amVvtSma2cuvAVviZq/+C0d3dR5K8W20kvZRSqoibVxa/Ld0VZzGM0c85nUcmJXaiJrKzuPnHGmw07SO2l77KTiXOJnKiZEL32t1hhWLAYIXDEAYVlCv+K516JUEyV9EiZa1gKUED4mp/ecgQ7pN/RyF75hUEHeyET1bGTAy8wS/jFQ0eEcrDlHed413i+YnuZGwW3mZKA2G5K5A0zNrM3EPPM4tVxsd9uVu7s1uVoyIZMMWyD7fRR1aVNHptQSVYeXItqq06r/8Rf3juBZ8nE22/lvOCMy8VO/lpTRn6mHHz38WPlumvLUK5LqLslxPoXtKmcNQqdQ9QzBqhSTGzBsMs0TEXZrjTAT5kUU2JyxBYd7Zr007ztVSGdM6p+YEA48nEP5DOVtqpXU+T6XuDgXboaOP8sS2g7ClfSnT3LOUY4c7z9SLJq570YKdx+mE5ZbNMkf4oWLPeP809ZCixzm807zJbHUMOGOHfsMx7jBnBWwbmC1i8//OhYO9oQR04bWoD8OW4myjEWO/E5FFA7EmGqnJlA5Ypn3OuNYRI/Q6MAGwap3dGcWA1GWUzNoywWH9r/dZR4NTSKRGFKUtbs1RMsR2SzymQ166s1xuHNJD/c6OnpTtYbQ7cOQBA/dAFlvUhMAKo2d2hrSvVUEu0PzHYy1faKP7+d088+ZpzwGvUb8XAPvOWr6AKItbhBjoZv/7Ug96+NPOQat7xNqLzwhmspJZ8J48cSmUesNdqCBgfrNnQkoV2vKFNlyRa3I2onoEs9wi3zWYZ6BBSKuDGOWITmCyLSRyiw7lZlyt0Za2lq8E9xjHAXm+unea/R4TFFp5sGsWTm34d1Jtyv3JnM+18QNV346kqiFJF2lJYchzHDiSeBzp5plFg2fiT83GytnYGWZr6QRgk7zdudOpw0hQl62ZmpXksjtwd6IrvJpKaP7pEBC57QyjojWsEWN04AtdGcz98SwNS0/yjlVmUYUQEyeMMDka223M4rHRcAixMgjDFDEvGlkVkL++gNOhawrNgrehXg0hmi0F440SmqrL6fY7kI8OipnhyGRtwqHwY/oxJFhmF/pkejXU12ajrLtSbAytOVSDy8VcF9CmgU6uphdC/x2m5y/irqis4jpeYftNiveeeb6R8H6rptqSa2a/htwfuXMGucr6f1ghGBeQR0ITFcy296Oz9o16w6yu0BXxFaCUDbFW7ZETDv7LYirRtkXdaGmMXuHw7FJ1FmMwnZOQtebBdXciT85jLBtzmcFTU0HJzRxTrXKPNEViI0NQ2REHMWCdZapu27c4Il00g+Wp7PiNdQSfJbnN9j+k09ssEHasrCCH8IYadNFYYqMRkD+dnbNl6yPDDQGtyPonVIieGO1iF2alDu2kvrQui22Vdy4c3Dx75v08BYcSbQRa8oQwhjuFneKm+jtCb0hvFrSLxUVD6fAvhMQ1CUYo24/9WpKIeK04FyZms1Ms0t6aKmqVKRvYzuIYWmGj3+p/VTXUrWU0r8wq8AFjjmw5V9tzenK4lIqqoLkBk9lkkEGXcm/CyzSl16fE3g8OP5ciVPjZ6JjNnEU0IbEVfjt8RcPPz3+QiVNZC6xeqJe1XPxxV1So1ooa9xk7IDvmJmc3VhJiXOjyALHiQtye1JkQ5Qw9sxFxb6H7YmjXt62wRpuT0pLO+EIHXIvUwTa/Lp6SSoy+dEvQQFxe3LEdizgfr2En3SbFft2kdsklyaZ4UJSZKET66YNxeJ8IRNwqm+DqMT71UG/anRdmp4uYJ+RYkoz0igj4PlWEzPEWZ6Ftkih0PRNAsHYsJq17uCAWOMyjxEPsAt9R73dDtJyLOby4fYDdnXY7dBgKh47+bnN3jIdZg6/rEzMML56FKLu1v2w8ZA0whusb56kHPpSwqUELrfpUM5d81093YdIISUxmn/mJJcykiZ2ycPWZL+8f6XfbuIpRXvwvnEg/oxlS7A8+TBtxpZCgprjUYRZTBcRTJUHlQt2UMZop+3qLKeZrIjCMdFFzp3WHGsW13bGyolo1AVynm9pOc8jL58j/Lt3pJfpw4f//fhLED8a7SILQKANx/BJT/R9xt7NqLQfa12mmPMksgt9z9f3c3u/TxONG0bE86a9eeeEQ9T+s7F2YXQFQkl5AvoX1arSt3B9BfdzoqW8KmrutVeu4jRn0ZTO1jEY+xJXZSFsqTFGYbDm7FHYX6bYRsdLQQ2YqKtaNY1h1G9ErYhIrpfUSOx5siY+biuj8aFtw3KvmQrFOpikSqfNBsTTjq1L0qurC9QDqdjkDMGIx8+pLvQmT8+2AzinbZMsOSgYi3kUOIuSg7dpdrHK2iI/uisW9MFIrJFWkhpj2CKMZ9XgDi0uyZfkqcAgmlnDbgQAY2FDoaIWstZUpkZicJEEyxerB9E05SPoN3Lqvkqmpr4G5SS5Sx5vnsSQQr7oCB+TMadAYEsNUyG9/9iTM19NTHzctsJudwALhHZRV9qTzABg7pXMVExUfzOU+hZ9jE5/iirebOhCZXyaeOJs+MBRJCW+XrovR7s4V6vzJFTyGTJVoJFPjcwVeLoPbOSxaZYrNtI9vPG6EnGDr0z0nVk78S3wZLTuiV0jviSs7YexREz3bUvlIj0QtLB+rrO/Ene300/mU+T/t2BY94U/c+O/r55z4v+egf/fufOn8X+fyicw4eyCAGduvbZSq3unxOCv5lO0/4eTnW6ntWh2x/mfE+V/PLeK/V9H/P/T/I9f/2fG+rfi+MngwCOs/7m10/V/Kp856x932tFOOArCfqfHYcxqOxO4v9bo4cJ9zDn/V1fXzqXXf/XM6vn66fn/ND7Lf+s6t0kyKVVVcW8wGO+rdhTfVhoHakjW9DLLQNQ+FcWq1g0P6YJaRYVqrJOMsZvvW/8wgYC8Nh7s7XUjv6z8diceUvVGHzq5iviDo8FeiIj7nbF6a9Ib1pRGvbdmYN5bsYoPwmEsXmi6XSU9oUWTwkCSlexE3cEBUgKg6KDTpsG1wj4VK3bd6qBlWOVTEU/YJKqMebqXaf7jwZAjGTRgIRVz6raY7rER3Zk1NAZD/OCI0DJohK+DcpFYKxpbTf3tcqn0d72o3QmV3+v0qzyOhnrhhdXh3TI8fgohCYlEMkhIB6K71Z0w7sRqtV7vxfDwj6r0Gmy47kqj2SeQDxQ+oLtpG1KF6qiztz8uem0wDKGrzr14pxN3djpdPKrHrI0KRxcQJLF4GrVoUNVgqbYG3S6tHMEbc8N8GqrO//uWRCUI++MLbAV818Ao+2hKsQPV7KPURKc/7ka7BU81EOgBfiVTb2ALtKM+16Fl3iUsc8v+QtZNKvHqHSUoOmT5RlwdRe1JK2pXewOZiPyeirCVkyKACyTQhTTsj06zuD2Fz4zz/60nxP49Cv935uz5U/7vaXxmr//eYECnatAede5EASL8xHT8nriP2fwfrXp2/VeJ/Tvl/57KZ3lZHf/6+EukBPnl8e/hpnH8QB0/gE754SewVfmcyj7Hl18hNAOVvWsThfyWan1x/HP1CmOJugwsURwCN1W+ZZQHJXQmJi50lDCnpd64cUXKPqAWNT91/LPjB/TfH2gYH8Gk3wyBHUTowIiqCA39vLq0fvXqS+uXXgte39h+dfPy8X9DB46nCYd2QGrbBw/fo8H/ROLXiBpPwfzm+DfogBOai+Zc0qPQ1D94+CMpAWzgI6sj/dL8YU9ADb2PkOU0yp9r05/jnyIweQ0RmlhNOBwN7tCp53u5/VXjjeSVL9i6kw4rOWqDvu+5wIQdTMnEtPV3Rz0+e5emtAjbxWBnMh5TM6iLM7RSOprdj1mcJ91VNHCpBmxXSqxiYwNNZNn+v+XEIArAPf6STToYs/TYLnUHE9EVsRKd3nIfqEvEpSNJ15/u/w91LTpAdMu3JJE8jNb7txtJBqiWVK218GJNqBr0tIgyiHd0jl/zZsDJgyU5MmKSfJHgOi3zfRos3JOSUesxhmN+hbDqQ+O7ZKZ1/BNsGBMcyacnv2ADjX8yBmRlJz2PxI6BQcTH2pbjvvi2fAFvc3aV+uT4l7AhM3UyQVVsr8BLE2bf5qaAXYzGY7vz2KfqPcH0942JmkMQpCF4bP1cuRkwxMkLOxQ7ibdUZhA1jqBeyaz+j8uKScyn1FeKfKxfv5Jacfodq78hNB3d6bTopojFvtrZGYV0vcT3wpcXXf1w2ImXu9LaMqOrfooHqLEIRkwZvkGGB7T078My56cM/iLk0MBn8ia2gdSwXlnBiA0O5lWDZvRjS5d4xRNKJGQLIQwkvTKQRJYHVjUa1ow2nx3/tnhVflJWjNtfGdT4kKnpu2xf5W8iwD5ciaC41Hfg8tzFKnrr5ItEr9HNatwJu/GybmvW2kybRGZtzLbZuDuORv2wSxvTAvin2CLmCLRf/wAjqoeflMVw80p/znvYFRo/vo8MhXQ1i1QScYk3PdZPHNUMatDv3+PcAk587DbI5l6gmYIdyEyWPH74vhDPbWRlnMSw7koFbGPCQU3/Dmd45r336Ui27yHdV3LkIiSTZOyQ3n8pzpcf41Dlr+uSoWgHAd2idk1AHI76APHvpTL3nJkYW+h9TPj9B+6ZziD0+1tGzy+YzlhWwc20SOQQnMHPmaKyhRv9/o3io/gPtDQfMXXkNX9geIH79NIvlXT88F2zi/7A5OzXoFufYIIA8FeSeKShroMFpk7pLDO5z0CICWN+RV2adS/eRf/inGyC/ZckYxzRR9ru1KERK1Hrc/fPpQTzzW/YtrQyxXqbSUdXLj/WDluE6l3KVNebaj1JeKFgPdFw5wp8pOV2SowZoJvgRfDTJPOI2hle8ZdCIfmoSpjTnzGP9zPEG8x4FNcyyPwHIpy/Myty5TIS+ukfW5LQjxv+TJCGGvhQzFHkLHROzATfatomREbZUGPxe8vhxU/LSrasEKV32TX1EwKqy/Mk/Fie7THPUpbn7krTSg71na0auw0VL2Zxl5o46lR/0wElNAhnzqcEJDmhzKn1BfXwb7X8TJmzf6CDvlkHbuxWWr0/WJ4czVgzXmadOJTku47P95d8un1cvAP/lSD9b5yQy93/Yhr7BQ/lM1rOT2ZcY4rAr+83C8C+bZs4Ae+QAX/uVCCIfA4KrPyXwtbtyVC9POjCeeUaDH2KGEGa6PuaS/Bf5pCnCIinLoed7qEQte9H0e3uYbnoNDGe9V/xkfelTgOZW3BgxctIpitjyq4/7xFpiosSHldfOu02z7BRfKZw3ABzeKMxa/ds973djZqapxb8AfNXX9j7nL3BPvyoGG8+Y8rtcmwSEIoPBWFYmWlPYYfhegv5wefNsal7Ti1yAh2XR8Ex+AUdVB+oq3DF1ou92TdXWUEMHa3KXF5/TCv/pZKJH/+8hnK7VWznTAB5Bu8JhRR80vdXB9P4RsD94Apu+IHP0B/vQ3sncDp0z1TJ7vWl4Ul/pCwjkGdHzPVGg+ETYbHQJ8FdeFaJuPihud/weiP41gOhvHSE9cJ+myC6Qxi+r6pVyAjUizKjqkthLqrobtSa0FN9Te3QSb43CkXjoy3+aq7UK/1jHN6Ogh1ekSIEOv4JzgmJXQEW9F+ZUwEO8qahsyKFOQkysBnnn374Y3vWBZNRJ+h1YnbOb5gAlfd5Fe4ngTE+t3Ew7BmnD1SM4mc6VatAzCW0jEpawlKzp122mySboTn9Hv4LIE/P6HXe6r+0+AM2EvXBbSwzy6HZL5BpwgXmxgRNl+We+bG9SBJyvk8/76vcHM14eWDC7jkH8AOhp8BLuzdrnnqewfnizugiQJrmT6lzdqZQZ+prDZ1dMyBOphO1G1kG3sDyd9iaWeY6lRQ34WvtVQKx48TF4f7xV4BAbmCd/p2w22kHnAcyaUyvBWYOPl0TiZ+A8QX5bSzASRvGN8s8Y8/RQvgPP7Pss+uXZpjeWQxvZg5//AXxBC2EelczSTli2u5F/Yitxm/oQW1jUH/8jwZuRCyJ+1AOB+r2KzkgcpdQDQ4hHnykgApkBpU6LXkVhHTKNBtMgR5+yjhZdL66pxanGDz+38qcaRb9GYWtvJJaJ/KPNpnFpXPnU6xdahwfg7aJuIuPSHShZTPmNLp1oVSaL3GDK8KkLzpiK6lbXjajaXWjcBRr/1klr8RYoIid1jRGVEQn3ok5jmu7TTsjChGivdNDJFdqlnuUVoyoLwh8b2ExMXxb/bJqXpwpSITu3IoQ6Z+jGSBA3cLJa2KOoMn+vZLJ4tVQBbJX5IJPaTVciivHCbUCEu+PRAQKv/UYTmy78EoY1UwSrHfeUfeOLiQV2nQXGsBvCGl4E4HrZS72JaSjPihOBEe5kNj7x8/MVx2WaimmLYep3h2PwmoXXho6MBPbeMcNdfOe2JbLfcx7dfv1q55jbo40NABvsD/udT11JPHBl0ysAh3cVvOwPPIH2H4PPzQDSNf0NdSWlgQgNdiK+GUGlMTH4nVOnsswOXZxLRlI7dsHDMJRDb/8aSjBD7E05VSb8f7gwE+V2OYg+26BZsFpDLrp1mAI950EVZcMPnG+hBqew4+GXhruDMJRm/uruXgDXPA8PUf9MoYQhF34UNxTGmc0/D5jNzgi8tginX4bF+bBiNZhj4VjSsNH/gBk8zYGoJDaGAwRTEZQM4pbif+SzIqKwmHEoL5gqtmLdlNNmWJSNRXeJy3sp0HXeuHQ9/ErgWqX7taMpLAz9niGcI3lvCGmJ4M7Uu/5piDScy+2O3dUPD7sRk2PUG2v0298Z3hX1S9oY4jGSn149wI2LeKSECt4Jxz51SoCTowG3erOXvnCDsOtOgrbnUmMty9YU59Gdzy6gHR1VTqO9+hntDu+4F18Tk4VdM9u5Lr/3QGScWHPraxSK8iuXGWn9Ab/S2105WVA3U8m9rzyXlxGQxe9pGFN0NlUqentjPuK/qvejfmP9h5TBkfTEKiOB8PGORqBd1GQ6cVlac0deA5u9q3MNFqDLmHgMztnzq7VX6Amrw3GhK2htsdS+wNa895EeB/JoFIzx/woggYl5lIdVuEQ5hxVOCV1+U1XglN7cZlGlQzSk9+CEEcprNCM/f93SJGeXAFizIAJJKtZgKgiWJxjWMi6yswHIzjuVc/V62UazJ/+1/9RqQFJyzyaTOey5SHKgI8i6uI7D+G71Heo9ompaHqp1lADrT3nKfEcbHrBTjfs3/YIG7pNrz/AaR6NvNnIn0X6Th+GS0iGNxrzgiVLotKdy4nFZCuRu4hUi+/pnp5reNHj1xuGKGnfLQm8ULSFdga0zXqNFWwjY41lys4A5QSrTBGtQzwgPl/JKuinvDBlZ/ipnhifDiK2WKP1cncrekgPZNWAIQEA8xmYIC9asqa6L73guIYKwn03jUIu1vAe6NGVuV3OEo30MM7lh8E9uDglvTXYia1g2ry2+zLtldp3dHO6qXCcn4jeASV30+CHnJzw7q4h2prPh3PJXdpUv8muH4277q5nIzu7SLOQYTVBBk14eJ3nLH+eABX2lUWHdN9n+LUiEQHLcT4SWQnE63xRdqQFLinOd5g9HfL4UIQAkIkb1c1UIf5coYRzoXctQEQ2n7bngOiA7lLarMO13fgNBE3UEN0jaVCNqbOdTfQLifnMY8XgwXcSYqBX+FxqhWecIItwEF8r+6B3k7vdpp4yqoCFyM3nKXEUzJg+Kj7rXZTczB6+j4uOpIVxTX4I5z4UERm2Ey/kxa2N7Teu13ptvUYIPwLRwsOfpcaXUCnh6b9p+6/Z9n8zjPBP0Mcc/4+1+vm1jP3f2vkzp/Z/T+WzuP+HdrFgvwghtsuTzvKQrrVwyRCPENcHYjFHEEQ6CdGkW66qF0VeqxM6wmUDDu8Zr42a2oYAa8wuJOLyAVnkTkQ0I0q8VZ6L1eCgr/P2Se4940ASZfxHdLwnJqiOk8qCDlFKCiOiZJdoBJCs4QRRk/54MEGMXfEE8ZN7unNHv7R59er69a2Ny7geF5nMJ5fvyxtbr21vXqeKL7ywekEtL6sdWq2YQDNU3b2G9nlh4Z4+FbUnSmqBiB+yA+EYYLrcl3NALhnS4VCSvssD2A/EnLu5hnI++cIOWHnmulz22ecX/+ZvuIHa20CFLQ6gg2BGRb4CCG7xzjsstjHRChZ6qyQs35E7Jw60QIPT80EaeA1Jd2qokUwt25lZBMGOKirLLHEf+xa/SxeMbx0Q+AYHNQ1slKSSgWYLanixrARS3Br9rnX6BEMI57KiGp6E3MOM98R3CUXiqlyF9BCju0PCbE818o/MezpUU6/tOfBKctG02xvIqHq1Qww3DYXDeGhJGX1NkJbzrqZko0YuLTz5nSRcjMEV4EBRucEhJLFRWWgTE6Nlagxtg5YJ2Lhcw56h9332mHnRbJBUXRmpIU7NQpRPOtMPUi3QPrNpb4XShAdEOZzkr5rSJNRO05ySBctwxH8vC2+mRZTyKCaO7PpoQPAIRY7qDDtZ+aZ1x2MihcUy3VkKIm/OwH9+/u0k1AyyZZdrY7rt7NG6e9LelvTjWSnk0pgDxIBvKWN03/TRdfp5Ap8i/g86kieY/nsO/7dyZuWcw//BT2jl7PmV86f839P4eJ53XW5kUb89HHT647jBFM7hCnX2a46Fqw0NhSxWdJrY/iTsqtD4zaZygHd07m+kAt9D0mXbT01dGUv6K6ny6uvrl4i47fVDalpYFpSXRuGBAoGqqDZRR3aslczfHU6mtR/GdNRHPJb4AMNdvXsXibSIfHG7dJhRBSKE7bjkTirsjOOKjrSn+Uek6oIrcKiS+716a7DzdaQOfyse9CVR92TU7XZ2EI0utom8357QdbmUSTO+UPLvihqEtEIVhUw1j54JnEEc6ASfAQM4l/cbp3Y0kkh4FZMGnJats3sY6GkHdkE5Kfj3N156dXPzteD6+var4HNBapZFW5unQ6yr1e0Q3Ep/p7kiYsvHETIM+Ah8dhAwWkm2ARNntHnTu765te3dKnPQLd2Ij3hYj5VC+55HQ2ko6cszsS4bnHWO63pgqYCxlofTucYl6Uo4DiVHwI4EjWWDUyfuH4dupmMdMiffszDkekiYiLCggeSfo72mM4yn4i6mWtAcHMflnNmGiRaJ6U9bQJ+mVcnOSlAgRoR/tF+eESHUNCjSneIIrw/Y6uUTmIKm7Zg4OuhxOq2L2KWLDdgStqaOqds8U18xwT31cFlwRIOOh/AduOk5tSXLJkIl02u5lZbcTcRSY1tgoY3RjgULr7hOFjgMD7uDEEwadncN32OArdaOODi5NxnvVr+jw83dO/KSZILfwx6yyQNPNur64qPGsGTAyFaPrC4yYomEx4UyOndr+9PW3PvH6sZmdVveMiSDg4inmjXlJ26ZryPVK20J+axDVObbdx5x5G8TgtBFP5kvwM6jSQcglOMknzPWTsiE3nYHIWVsAuHi3mq9Pi3mYPZtbTbOUw9wwjX1tCo69eyuylNhO6jyQmTJJKfkRTfa+j51KTnYphjIDEcDtotLYMVvNL14nw4MAWinF9E9vPmCnq8eVdN8sUBv8r8yVTt/FxapiInOTI50xMTUYOz0mxINUbqQ7277Tuj/l5KjXKfihJAHUibDo8j9S5IdyUYm0AvGcGJOfKuxyjGGUMuXPGjxMiG0BPC1/bIhJw7emtz8ZPF9d7bKgYpkXbOdIb0urMgnfWJfxnS4RRINnDE6QWepXVEZ0mkNApk2fiUmyx8m1qJskmssL9/T5mmZyNBsxSsWc657DLX24Pjfdar1dJ647LDcPeaMEIGrf2GJ+gOx5RQTS3z9qOHuO4FNQhw3zGGFuCpU5pDI9k5tNND2WuWpZ0/R7l98iyaEQo/2A3biFKt2nhdilr57/BVWoTaNeujo1KDIzXg88mke5dwptRdwBZ/1t00nkVBDWSK1G3aAGNO6ofZ2O31CnsM0mGBvIGlXS8/AQ9Bh2ZOsF5Y5glTGyT0281PEmQnfxXsmYH7UdzJB4jIQ7ELAtnUYI+y/OCxyiqMpRx+H4sVx5xnNjze1LgfDhVgQ9blzhK0VRWRAzDbDYD4zKVPg9wNrE4hjV5MbEHzzXZbV+R44+ZZdYvR9jgbuXENiug7J5aMXjSDtHvPdQ4W7Y8iqh+xG3t/jGnChcqmUzI1WuxPvy8g4S7geGf9rhsb/Fo0tV+Jsu/SlIL/5FlqkhVZJvGeSHWm9l77r7FKZiUMnsKH4ouSbDXWzsVav39J5MGzk2yeNUwuNli6cfeZzmyvFlxfBrzEOf12XpX6LbZOE09RJXzQf4XuvbGzDsnF5oBN6I1Z92IubyOdDBMAkgirkHPTQwWdQYZe4jRSjheuLyehSPpoxKZyA+ugroLILTtHJW5k/UYuSMOJcb0V67xZP0LTphOueNY/hJN4nxm7Quh30Bwe+zZxid/RCBG3WnZ0bF14vnYamaPRvT4g8IH1UQ96r8fj4Pf6dDDAFi6N5gxiH8e24NAVk6IOZSa4lXdJuGR/qPoEI0+DH0p1AMzO+JYHh2CQ7H+toakR6iM+D8AlshILtrKF4xF7hMFNdWv4kSyU8fIQWLrAEZl5geC1nFdBrSBTs5ERNP5OMvp52CspUxXyYz7g8aG2DjsCgukskGxutN2hPupwyK6da9Y5oQ3YnrdtNk7hC0HfnUBeUJOHsDKBOtV73nVxX0V3kxksZ3bA+kD2j9Jkz0PYW4JyJlDh6DMLFOOru1uyd4blY1xXp386k021z1D46EwAOnKqcFFHn8xLEy4doqZWWtrH8w5BageSuN7hDi7oTjQ+I5pjedUTiWBFCwzwELDjrfqGvxbRLS8mBLi48Jt2MzLd7WGb/Bnqd5syzo05Hkz5uLRXVj1i2SMuGwH+10tKiiCQwt+lxUuKrR3Moy86DU4sJr5H0Iylj9KHvLFO6M90uMwVmZ2fAXyotFTSfrZRjuxuFr+k8r87eAnIBFZKtIgpMgyGyoVIOFw2VoPBOGENn9rzys50hI40DemknUwmJ6Ga/JttKovBnOm1Ayw9BbFb3Oh25+Q22RWriRZNRqbG8TJt6pXyzunLLlNFFEYlW8ALRebzj3iZ9z5o14eBeWT1fq9P/VoiVl2Hho8FMHbn9BoGsM7wKRhHSOk12/JHXuFmvvnDr+W9zWpwKV5bhIuFJvMh4UcJv6OS/VETrwq/fXOHsrcIc0O+yuqhWJNkd7SJnrDbuAF7lAT/PzZ3qDf+cPkX6P81cPDEN4Bz9X31t7Xw2/t/quXOn+r+n8WH9X7xv8xjy2uO8dZKElVy9GWvyxOQqVG+2o+44fLNiAuyCO+TzNnaTaD4X64xD45JhYRORw/r1KxUWzFHTk7G2ydrV+VXEWEtfkcNxTb0WRcjYqvqDElNN5XG+cs2kKkkFQ8xA2MfwkNyGzngeVWswGrFVqfA2hpHsY9LEGZxMxUfnftUmgVnW04yXw/ZbhE5V2T8ZfZ/W4bnHd0oL1+pwEpgu/UN3DU5gBG5lMaXfo+v5rmxvvB68vn49uLx5afsH1zfyWj5W65VLpctXbmz/INja2GYDNdtVQy4DuHrEnj5eB319ayJemlgnnXGR4GgUdK5IZF3jHFhBvu/1QiBDh5cq6l0Qfh/mcxOY7/FS49EiiRehz/Kz+jyNVLowueOlsuUkSfF0liBztfKy1WxLB+Eo2h/AnFmnb5M3bbEkecxXb+RFFZzC06fznFgO3wKec4zV7EjKGtrRaBiYfeVeAW0HGLE+lJFhqjCP2UudPmfdTObZUE5bziwaScPIykn3jEnYDd6WrMYFaXnhCpiM2UnHm9AUk8LWB+B04teyDuTdETSoqJ1Dzq0KbOB03uKqzEhAXQyzOfuSuRF4C7A8SRCLHzddTYiTV7WS8iF2MuLiZhxJXq5OO6INNkZ0leB2dOixA20oHq2iljbqVTNOsZrg77XCfh0RgK5XlOiXTdjMSzp5q4MdBod1jUWz29qktRLpJlmlghS3SfAAiQ1yPwmD4rx4Ra5RQxPJ42NoEowQzx3wkoh98qkCs+sn9ZKtkE50i0eFYIXm0M0VLIlzM9UltXBBTmGuODd/Go/L5k4z2+7PFi1lw+rjOSEjNv110ral2U8vE7RJd01Ho596wUrCOJH6tGypToAaN+Xox+xO9Cu4cbwroaUE311U/xVCBBkUTYZVTpaUB5WaqjuoUiI/nCWfEwOOR7JKMUngCg6yonzNqarpo2ca9LJRRSVqlxN/5eF9xw/LeH1JvY9tfK9ZqWclS3ey3TF1PvrakiBUp5TO0DT81AJpY3VjU+Ilzzqx5kFQ5B7aJtOrWCKDmmIlpx2ieZgBB5IDZ8ZRNyc1+8wDwGZcHdt0nUW7s6ANB1mJGIE9Rx5MmWvV8uEMSP20qeppVWHs0qhCIpWmUkv3mAsPhAtnVqChu6yo5FEQQu7uMrd+WQJCTIYoCXoD4vw7UVu2RXF+3mfUuiJqRv8Nx4aHHw0O+AYSQvQwOjS6M+Ltx2zRx4ojeja0LhDMQKAxsRlkUTSkhINdJTy8Ubnp69BBp4WoKOi4aYE+hdCKnnk0rN47kv+7+ioHswyALO5LdJxgP4z3/W7U3xvvN79TZtZhytLkVibFsU07ByqAX0UVwpx704JGjbICD03AWBs+C295ORmv+JtzesxEVcGp9ECbGKbgwEJ2AHOwNgUbxkmxjoK61CgPz9brt6ZCZskeNaXFVyR7oEuW2WlLY2KCLU3fT+mnRVvKqWLtvzyTCXbqVpuaulWIKDpLG03dO2qwydT9f8YfX2jJvaNynrGrGKqT4DzXLk/JtypUv5RLs5oCZDGyJMez9HQqa5z3KZL/iej76cn/zq+tOPI/zv+5Vl87lf89jQ/dn7f2ibVpq/2oO2RLIyv7UcN9mMlxDEIqqCiiEHvm/mqM56whbFxzxV04xbqdHfuzF7bMdxFrLSgWS8vCtja2t69ce2XL0FdOE56w7TaSbenq5itT6lwd7HmlzRuXN264hDpTif94pSw5z9Qy91qa9eWNl9ffuLodvLS+tRG8cQM+fFb/AYtKbLKqlh8SW8KKQ6hP+hAwQtu8fAdmIuBuDGAluut4P+zbOG1EEKEOtcwOm3yoVjhBKijNDMElzbrLUoPC9tD6dgmKI7jMEldD5JR4oDu0tp3+ZBzF7t2HeohxjYMADt5s0d2wN+zS8lrr/dfX/zFYf2Uj2Nq4tHnt8hbNda1ex+BfHRwQjjCCJD4atL8OuUH2mwN37zBrdAThMOhwaDqaIVw8hlG7Vtr43sa17eDS+qVX3X7Oq79Vq2fon3N1/qdUwlhosV/ZuBy8tHn5B1RnFUSFLmCS/y17r9E49j2YQ7PilIutKJI4GbpQ9GgROE1cdJeAh6GLeBuBH81M7I1tYIsQZ4z3QK5vaM2l/8x4dMfXBhKhEeYA4rTC8RoPQrvm0xq+fmVWu9siYNdsLos+hRuW5pZYF6qzPfsQi1ubTbEim8TaqM2xe2MeO2AeW5doIyErIFiKJ0RJ/HLNNq0bBQfFhgXSNkcTwhdTrEU5IsWRIqc3vm3ZX6ZCYgmlv+m7d/oa3ciKYjJXzSxhMTd4kJ9OPHAbSHNbNJXRLn/1nv1B9dle9dn29rOvNp59vfHs1n/2kmaIJepCzc8k1bcJ3mkZLnf2eKv1u4cVdjBlCktAmEBqzsBQB/uRVleIgqMVjmjr4CUtATW+G2jXueriUVvaR9A1CYbTInrPwlX+QrgLBlhGBM0uSmudmF/zy3LlljZSNtD1ulyqbfPy5eZq45YFlRQZYQhmHkADLJ1VlL7krNQdbGV1jm4TtzF9Bsm8tUs+CAXHAwrlbMLvXtiGl5lAw46pGO6JdJ/rZeCVGvvNqgyyYZXeUl5WF5t6/KL7Tk015eNgnRrAxOqZ3mCTFF2P58ImKa0wjox7MWfLYBIKoVpqlXWLmXFjRXH9pAX10ZV0WOsODrAX9a/JkHcmr5y+5y3xMAlYulkWn1BDbOotF6/1MVHqHToorIeKfUkETCLR07hnBsUFJWeIApxZ/kWBOPplvIpYI+aqjOAqWN16dX317DkgifciNiAhZ294sfai8Re8KDddInociUKbk0EXaYCLtmHj9Kbp+U2JSKNNjVAihlTdQ8WUuBXRQUXHr0SY4LA0f7+1eQ2GETHuttqSyIrb0IGzSvoiaQdrYZ7FFO1YY+pB9pw4Rs5+acv6JSVonnRoZIaJl+UoXSPZ+Plx0yJAlASti9A+xe0fYPthcWQjUAF3HO7EPh5WFcRrtoMy7EWmMBL5LnkJiOzr9bGec5ACxmyuR7dDX5CGqBgPWr+DPzW6Hrp+V5AkDNkoF1AklhQKBp9PEsaFTPWKA5fMI/U8DQSBh7VrqmZ3a/F+SEhJF9HafnSXIBnFrhqAu2wNeoQvdN+Vp2ZElWRVcKZ0hr4VI8/xAgLlHE3sIUGrYXkvMBBiN9vWSFtTm4TbowPIfEdRL+LjxChTNb6YxvPrwSdmIq/VakojGHO1wtxGw+PwbaNkuNwHv2bJjNOLaFDkcSyPK2qlQpuwWcAPJnCV0QmwxqNJHx5P9pCB1XMzwyZaNQaImEbfDDlNo5hubOeQmGUesaF//Dfj36ft7OOmx8x3y92L+TYN3mbJsYZxGLPXnj26Cq3z7EvJUV5KkeGbDYbDLQ0kEfXYuGfW31cEMBC+WDkPfhiXbfnlursxA1gq9KXhugXinXQxS3Z0meMJp9s1BvipQvED4HeyUiAUGjPjEUxdQZZGRIXolEjfAWvqGh+5LNCLEZgMwZuZ/PPVCZHerE94yuuiUEHp3DfLUqdmocu8kf6unyXQpoe+84udjso3Gytn6rd0XRNvupmgtuXRV+iqY/ozi8Qtmu+mPUg2dT1n+UAFk1+mnfxacpMFxQWjzS04c+3ZMn4x9wZwIVWdC9J1ExxxAeKWl21dB3fSlZ0HFnqsI3BqaY+Zsw6Es4J+gkqR7B8QWT171kBEK4PzKmPjqVC0oRfxCKMbQrfN2HrAuK6voMB3IjgLyn+K5H+IvPX05H8wADzjyP9W2P7vzGn8j6fycWVyLIRDOK/o7piYGWtiJiU9sYMv5WV1td1ONwo4Xpt+5Sp93xYPYTE0U5Jhkyux+D/SP0qlv8u0j/PJNuh32fmGrzPG5Xitrg2j28QPIdBVhit93tTkSnRj7EbMWSTW1EzJlfNxRpf0WE5V4RPBlug9i9RHG3c78TjWNyP3Dfj1OsO6aMebrsYm06yDz0KNLcNvm9k01LOxp55VU8bHXcXdKBr69Zqx3nbneYg4+/zL+oeaR856uNP/pnHz9PP1f4rov/gvxbXx3fET6WMO/UcK8Cz9P3/ulP4/lU/OQ+101/9VfYr2P3yS4+Un1we2+HnEdZu2/+t1Z/+vcfy3tfp/Umef3BCmf/7K9//09WfPdO1H8Hh3gTn6/7WVlP8Prf9q/Vx99ZT+P40PhIdYbm1tnzLL14tfKt2YsPapBx1zKD7EcMdhD17tONQoMTeZysCIf1YklAJcbKqMV/QQXt05rJOwgUm4OK34ganB9dcubSh5uR9FfOWFPQLCzibO4KzY5ha5agk1Y9aj9YYQ1LMSIFRpJ42wr50L8APu0RI6SUSpnTEHiY0Rep6gsKB1A8f1y92qJv3OGMOq9Zxb0hDKq1mWEDzntD2EhLTGkl0K47neQbNiAKYchYe3W1EwDDujRT2JchYU02IGJmq/ecEBJXQEFRmBvlb+WCG8VQG5GhRIPFMaBnPv0j9ilpAk+gnnSgblpkjhXXVAWhdQpASYI/0vlv3fyyp1GknDeeVNQ0kDR1bnjyW3z/00GogFuQ4m6EUDRPsLmH63BwFNP4Dfjlb3czGczYfjOAgD7RbnqOGgVXcVKRzKrj3pDWP/XhLLDWGmV+BuIEHjGiZ4yLJcpdveUdmCi9rSWioOX+wsMEwBJHCgUefTVKPRGNd1f6qiMKckTJopu7PUeSQwSw4j32aJ34kmePJZYD3Z1GJWw6uZhp2psy5j+txN8yeb/8Fo0N/TMSBz8995zh0dz/q5aZP1QhDfaFTV8SRPNvgTL1w/GHTbgd0niw6dXsrIhKpqjaM7zltBl9pQK1/z9AIWBduVCQajQN5edKInHdsUtEWcgPKjzPXeUW6aDrl6VSwKC4iVBUVyOgRsyhHRgUMIFogNcZzAwRnZxtuTsOs75iTe86v1FWIkV9fOnD13Hnpb92HqUfnETXnuz1Lx0Ae7geZJgk4cRL3h+HCxkV+TJBhedh/lx+Xpau4AzJmNThHH4tyZyagbgNEZTBAFlrMQJQPhtezAiobIYRfGK5Cc2layhOgVJuQjGQosX8z7NJIza4UDRi3bdlG1a4Pxlb7vNengMK3RIZq8kqst7RaMPAUJokgBbBoDs0UAEfAfwQCKVgsBJ0KphxerXOC6aMxyxlipF++RWer5onNtdn13AzEffiW+YpRM44KtpO2m2KTTddMXThiOK6LV7EbhHdGHxmE3im38K2LZCXHbjkFgHI3fGGbw13DRWQ9bnWTK93QF8cQq9DC+pGsI1ZBoR2UxHRJrmaQbCaPJdIUY8m2Oa9YfWFZ+0E+CGSU7J+Hsp7oBL3nft27McHY2g26keqfBEfogZCiYtLodrHYBccebcqQrGHEypsyYzaBdD1YvAH+4sbVdhd2xl3SVzCZiXYN1jEs3UW4Yz6y8flreKJsKqX7TraSraJXsrCoMKAx/vdsVk+hXUBJ7tpq4kEwGvSkr472x+XoaLViPem3gtJFy56N26smTOfpVBrX1rnTMPxkuRdbjZecV627ZVCtucU+v2RZvJm0v7jxPNoyLWm4NF1/TyJRqh11nWvmdl9tVGRTWOzMwDWigbrxyPTVOugTSdWGy0+uMs1NMHEo1vO2TuU7QSdWYqI6f4LuQpaYkj/GEG2ZKLGnyFqTE3ylrLycxC6VGXqhLzG/4K8GWAe22Bv3dzqhnIo17w/Cwx6HQbQ3jh6WfZOrZuFLUkmmD40AxjlIxe75z1m6OrYvMcKYJnNyoIuyEFnTphy0J4eddokN3oMt0aClu9Ss43SIfooT11S0r87pxtmshYFRD6YDTNPH9DnvYmQe6uEV7cdAP2p2YLYqTB+PBOOzmWpE4Hkga7jn+5oAV/aryjc9xN28osQB3QxOuwvdwROcOQk3W65JP/Mge1+Ho8uCgnxwvJl12xLfUke+tt3uIaDoeISl2muMZHww4FGtMzOLtKAB3xIeZDgpp20z8bu952dHDl7+RIWjpCazUk0kyKG4hCy7Lj1hiUxvsgH/3OSqlSbrgOa69HCkcl37ZpE1dLPRZYlfomJZa7yyTMCeyn+yUshwrSF5xkldyjBl3WhM1ujRXExUv3ZVG+kJUFN3QpW5uhMMhxAoc4HCziq2XDWuoj8pCBlE6LLNhnzc2rIsQBrbi7sG2lv1ewK24Q0CbuVgfhpTnJVIqgcpN4MGtwjEZx1QDS21tkIAshYJ0JZ30b/cJhREoAnymdtBgvhuiBmK0RoG20DoJSvLxf21zu7r96saNDS+Nk18rSnI7DlxusE3cDFcZE+R8Pi5+0+Lt08+cz3T9j3HeeXxDsLn6/6z+j06j1VP9/+nn9HP6Of2cfk4/X9vn/wFRZFtKALgBAA==
