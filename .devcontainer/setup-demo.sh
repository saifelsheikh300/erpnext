#!/usr/bin/env bash
# ============================================================================
#  setup-demo.sh — بيجهّز Codespace كامل لـERPNext v15 + تخصيصات الريبو،
#  من غير أي أمر يدوي. آمن يتشغّل أكتر من مرة (idempotent) وبيسجّل كل خطوة
#  في /tmp/setup-demo.log.
#
#  الاستخدام:
#     bash .devcontainer/setup-demo.sh              # التجهيز الكامل (postCreateCommand)
#     bash .devcontainer/setup-demo.sh --start-only # يضمن إن الخدمات والبنش شغالين
#                                                   # (postStartCommand)
#
#  اللي بيعمله بالترتيب:
#     1) حزم النظام: MariaDB و Redis و wkhtmltopdf وأدوات البناء
#     2) تشغيل MariaDB و Redis + مستخدم داتابيز للـbench
#     3) تثبيت bench
#     4) bench init (frappe version-15)
#     5) التطبيقات: erpnext + hrms + plex_theme (من الريبو)
#     6) الموقع site1.local + تثبيت التطبيقات عليه
#     7) migrate + تخصيصات plex_theme + دليل التكامل + بناء الأصول
#     8) tune-performance.sh حسب رام الجهاز
#     9) bench start على البورت 8000 في الخلفية
#
#  لو أي خطوة فشلت، السكربت بيكمّل اللي بعدها ويسجّل التحذير؛ شوف اللوج.
# ============================================================================
set -uo pipefail

LOG="/tmp/setup-demo.log"
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BENCH_DIR="${BENCH_DIR:-$HOME/frappe/frappe-bench}"
SITE="${SITE:-site1.local}"
DB_USER="${DB_USER:-frappe}"
DB_PASS="${DB_PASS:-frappe}"
ADMIN_PASS="${ADMIN_PASS:-admin}"
PY="${PY:-python3}"
PORT="${PORT:-8000}"
START_ONLY=0
[ "${1:-}" = "--start-only" ] && START_ONLY=1

mkdir -p "$(dirname "$LOG")" 2>/dev/null || true
exec > >(tee -a "$LOG") 2>&1

say()  { printf '\n===== [%s] %s =====\n' "$(date +%H:%M:%S)" "$*"; }
ok()   { printf '  ✔ %s\n' "$*"; }
warn() { printf '  ⚠ %s\n' "$*"; }
die()  { printf '  ✖ %s\n' "$*"; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }
# مهلة لكل خطوة تقيلة، عشان مفيش حاجة تعلّق التجهيز للأبد
TO() { local secs="$1"; shift; timeout "$secs" "$@"; }

export PATH="$HOME/.local/bin:$PATH"
export DEBIAN_FRONTEND=noninteractive

# ---------------------------------------------------------------- الخدمات
start_mariadb() {
  sudo service mariadb start >/dev/null 2>&1 || true
  for _ in $(seq 1 20); do
    sudo mariadb-admin ping >/dev/null 2>&1 && return 0
    sleep 2
  done
  warn "MariaDB مش ردّ على service، بجرّب mysqld_safe"
  sudo mysqld_safe --skip-syslog >/tmp/mysqld.log 2>&1 &
  for _ in $(seq 1 30); do
    sudo mariadb-admin ping >/dev/null 2>&1 && return 0
    sleep 2
  done
  return 1
}

start_redis() {
  sudo service redis-server start >/dev/null 2>&1 || redis-server --daemonize yes >/dev/null 2>&1 || true
}

bench_up() { curl -fsS -m 3 "http://localhost:$PORT/api/method/ping" >/dev/null 2>&1; }

start_bench() {
  if bench_up; then ok "الموقع شغال على $PORT"; return 0; fi
  [ -d "$BENCH_DIR" ] || { warn "مفيش bench في $BENCH_DIR"; return 1; }
  ( cd "$BENCH_DIR" && nohup bench start > /tmp/bench-start.log 2>&1 < /dev/null & echo $! > /tmp/bench.pid )
  for _ in $(seq 1 60); do
    bench_up && { ok "bench start اشتغل على $PORT (pid $(cat /tmp/bench.pid 2>/dev/null))"; return 0; }
    sleep 3
  done
  warn "bench start اشتغل بس $PORT لسه مش بيرد — شوف /tmp/bench-start.log"
  return 1
}

if [ "$START_ONLY" = 1 ]; then
  say "start-only: التأكد من MariaDB و Redis و bench"
  start_mariadb || warn "MariaDB مش شغال"
  start_redis
  start_bench || true
  say "خلص: $(date -Is)"
  exit 0
fi

say "0) إعداد Codespace لـERPNext — الريبو: $REPO"
echo "  اللوج: $LOG"

# ---------------------------------------------------------------- 1) الحزم
say "1) حزم النظام"
sudo apt-get update -qq || warn "apt-get update فيه مشكلة، هنكمّل"
sudo apt-get install -y -qq \
  mariadb-server mariadb-client libmariadb-dev \
  redis-server wkhtmltopdf libxrender1 libxext6 fontconfig \
  pkg-config build-essential python3-dev libffi-dev git curl ca-certificates \
  || die "تثبيت الحزم فشل"
ok "الحزم اتثبتت"

# ---------------------------------------------------------------- 2) الخدمات
say "2) MariaDB و Redis"
start_mariadb || die "MariaDB مش راضي يقوم"
ok "MariaDB شغال"
start_redis
ok "Redis شغال"

sudo mariadb -e "CREATE USER IF NOT EXISTS '$DB_USER'@'localhost' IDENTIFIED BY '$DB_PASS'; \
GRANT ALL PRIVILEGES ON *.* TO '$DB_USER'@'localhost' WITH GRANT OPTION; FLUSH PRIVILEGES;" \
  || die "مقدرتش أعمل مستخدم الداتابيز"
ok "مستخدم الداتابيز: $DB_USER"

# ---------------------------------------------------------------- 3) bench
say "3) bench"
if ! have bench; then
  if ! have uv; then
    curl -LsSf https://astral.sh/uv/install.sh 2>/dev/null | sh >/dev/null 2>&1 || warn "uv مش اتثبت (مش مشكلة)"
    export PATH="$HOME/.local/bin:$PATH"
  fi
  $PY -m pip install --user --quiet frappe-bench || die "تثبيت bench فشل"
  export PATH="$HOME/.local/bin:$PATH"
fi
have bench || die "bench مش في PATH بعد التثبيت"
ok "bench $(bench --version 2>/dev/null | head -1)"

# ---------------------------------------------------------------- 4) bench init
say "4) bench init ($BENCH_DIR)"
if [ ! -d "$BENCH_DIR" ]; then
  TO 2400 bench init --frappe-branch version-15 --python "$PY" "$BENCH_DIR" || die "bench init فشل أو خلص وقته (40 دقيقة)"
else
  ok "الـbench موجود بالفعل"
fi
cd "$BENCH_DIR" || die "مش قادر أدخل $BENCH_DIR"

# ---------------------------------------------------------------- 5) التطبيقات
say "5) التطبيقات"
[ -d apps/erpnext ] || TO 1800 bench get-app --branch version-15 erpnext || warn "get-app erpnext فشل"
[ -d apps/erpnext ] && ok "erpnext موجود"
[ -d apps/hrms ] || TO 900 bench get-app --branch version-15 https://github.com/frappe/hrms || warn "get-app hrms فشل"
[ -d apps/hrms ] && ok "hrms موجود"

if [ ! -d apps/plex_theme ]; then
  cp -r "$REPO/customizations/apps/plex_theme" apps/plex_theme
  rm -rf apps/plex_theme/.git
  if have uv; then uv pip install -e apps/plex_theme --python env/bin/python >/dev/null 2>&1; fi
  env/bin/pip install -e apps/plex_theme >/dev/null 2>&1 || warn "pip install -e plex_theme فشل"
  grep -qx plex_theme sites/apps.txt || echo plex_theme >> sites/apps.txt
  ok "plex_theme اتنسخ من الريبو"
else
  ok "plex_theme موجود"
fi

# ---------------------------------------------------------------- 6) الموقع
say "6) الموقع $SITE"
if [ ! -d "sites/$SITE" ]; then
  TO 900 bench new-site "$SITE" \
    --mariadb-root-username "$DB_USER" --mariadb-root-password "$DB_PASS" \
    --admin-password "$ADMIN_PASS" --no-mariadb-socket \
    || die "إنشاء الموقع فشل"
  ok "الموقع اتعمل — المستخدم Administrator والباسورد $ADMIN_PASS"
else
  ok "الموقع موجود بالفعل"
fi

for app in erpnext hrms plex_theme; do
  [ -d "apps/$app" ] || { warn "$app مش موجود في apps/ — اتخطى"; continue; }
  if bench --site "$SITE" list-apps 2>/dev/null | cut -d' ' -f1 | grep -qx "$app"; then
    ok "$app مركّب على الموقع"
  else
    TO 1800 bench --site "$SITE" install-app "$app" || warn "install-app $app فشل"
  fi
done

# ---------------------------------------------------------------- 7) التخصيصات
say "7) migrate وتخصيصات plex_theme"
bench --site "$SITE" set-config server_script_enabled 1 >/dev/null 2>&1 || true
TO 1200 bench --site "$SITE" migrate || warn "migrate رجع بخطأ — شوف اللوج"

bench --site "$SITE" execute plex_theme.setup.run \
  --kwargs "{\"repo_dir\": \"$REPO/customizations\"}" \
  || warn "plex_theme.setup.run فشل — التخصيصات ناقصة"

bench --site "$SITE" execute plex_theme.guide.refresh \
  --kwargs "{\"repo_dir\": \"$REPO/customizations\"}" \
  || warn "plex_theme.guide.refresh فشل"

bench build --app plex_theme || warn "bench build فشل"
bench --site "$SITE" clear-cache >/dev/null 2>&1 || true
ok "التخصيصات ودليل التكامل اتظبطوا"

# ---------------------------------------------------------------- 8) الأداء
say "8) tune-performance"
if [ -f "$REPO/customizations/tune-performance.sh" ]; then
  bash "$REPO/customizations/tune-performance.sh" --bench "$BENCH_DIR" || warn "tune-performance.sh رجع بخطأ"
else
  warn "ملف tune-performance.sh مش موجود"
fi

# ---------------------------------------------------------------- 9) التشغيل
say "9) تشغيل bench على $PORT"
start_mariadb >/dev/null 2>&1 || true
start_bench || true

say "خلص: $(date -Is)"
cat <<MSG

  الموقع:  http://localhost:$PORT
  الدخول:  Administrator / $ADMIN_PASS
  دليل التكامل: التكاملات ← إيزي أوردرز ← «دليل التكامل للمبرمج» (أو /app/integration-guide)
  اللوج:   $LOG  و  /tmp/bench-start.log

MSG
