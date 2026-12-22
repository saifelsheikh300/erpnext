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
#     9) bench serve --noreload على البورت 8000 + worker + scheduler في الخلفية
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

# bench محتاج Redis على بورت 13000 (cache) و11000 (queue) — مش 6379.
# خدمة redis-server الافتراضية بتقوم على 6379، فالبنش بيفضل يقول Connection refused.
REDIS_PORTS="${REDIS_PORTS:-13000 11000}"

redis_ping() { redis-cli -p "$1" ping 2>/dev/null | grep -qx PONG; }

start_redis() {
  local port rc=0
  sudo service redis-server start >/dev/null 2>&1 || true
  for port in $REDIS_PORTS; do
    if redis_ping "$port"; then
      ok "Redis شغال على $port"
      continue
    fi
    redis-server --port "$port" --daemonize yes >/dev/null 2>&1 || true
    local i
    for i in $(seq 1 15); do
      redis_ping "$port" && break
      sleep 1
    done
    if redis_ping "$port"; then
      ok "Redis اتشغّل على $port"
    else
      warn "Redis مش راضي يقوم على $port — شوف: redis-cli -p $port ping"
      rc=1
    fi
  done
  return $rc
}

# ملفات مؤقتة بتتتكتب بالغلط في روت الريبو: نسخ مكررة من الرفع على GitHub
# («install-bench-ubuntu (2).sh»)، وملفات .orig/.rej من باتشات فاشلة، ولوج nohup.
# قايمة ثابتة + أنماط محددة، مش rm عشوائي على الريبو.
clean_repo_root() {
  [ -d "$REPO" ] || return 0
  local name f removed=0
  for name in "install-bench-ubuntu (2).sh" "install-bench-ubuntu (3).sh" \
              "install-erpnext-wsl (2).sh" "install-erpnext-wsl (3).sh"; do
    f="$REPO/$name"
    if [ -e "$f" ]; then rm -f "$f" && { ok "اتشال ملف مؤقت: $name"; removed=$((removed+1)); }; fi
  done
  for f in "$REPO"/*.orig "$REPO"/*.rej "$REPO"/nohup.out; do
    [ -e "$f" ] || continue
    rm -f "$f" && { ok "اتشال ملف مؤقت: $(basename "$f")"; removed=$((removed+1)); }
  done
  [ "$removed" -eq 0 ] && ok "مفيش ملفات مؤقتة في روت الريبو"
  return 0
}

# apps.txt لازم يكون سطر لكل تطبيق. bench بيكتب ساعات آخر سطر من غير newline،
# فأي إضافة بعده بتلزق الاسمين (hrms + plex_theme = hrmsplex_theme) وbench بيرفض يشتغل
# بـ ModuleNotFoundError. الدالة دي بتفصل الأسماء الملزوقة وبتضمن newline في الآخر.
fix_apps_txt() {
  local f="$BENCH_DIR/sites/apps.txt"
  [ -f "$f" ] || return 0
  "$PY" - "$f" <<'PYAPPS' || warn "مقدرتش أصلّح apps.txt"
import re, sys
known = ["frappe", "erpnext", "hrms", "plex_theme", "shipping_custody",
         "accounting_extras", "eta_compliance", "easyorders_bridge"]
path = sys.argv[1]
raw = open(path, encoding="utf-8").read()
out = []
for token in re.findall(r"[A-Za-z_][A-Za-z0-9_]*", raw):
    if token in known:
        out.append(token)
        continue
    rest, parts = token, []
    while rest:
        for name in sorted(known, key=len, reverse=True):
            if rest.startswith(name):
                parts.append(name)
                rest = rest[len(name):]
                break
        else:
            parts.append(rest)
            rest = ""
    out.extend(parts)
seen, final = set(), []
for a in out:
    if a not in seen:
        seen.add(a)
        final.append(a)
new = "\n".join(final) + "\n"
if new != raw:
    open(path, "w", encoding="utf-8").write(new)
    print("  \u2699 apps.txt \u0627\u062a\u0635\u0644\u0651\u062d: " + " ".join(final))
PYAPPS
}

# الصحة: /login هو اللي بيهم فعلاً، والـping احتياطي
bench_up() {
  curl -fsS -m 4 -o /dev/null "http://localhost:$PORT/login" 2>/dev/null && return 0
  curl -fsS -m 4 -o /dev/null "http://localhost:$PORT/api/method/ping" 2>/dev/null && return 0
  return 1
}

# bench start بيشغّل الـwatcher، والـwatcher بيفشل على Codespace
# (TypeError: messages is not iterable) فبيموت السيرفر كله.
# الحل: bench serve --noreload للسيرفر، وworker وscheduler كل واحد لوحده في الخلفية،
# وكل واحد بيفشل لوحده من غير ما يوقّع الباقي.
# تشغيل حاجة في الخلفية بحيث تفضل شغالة بعد ما postCreateCommand يخلص
launch_bg() {  # launch_bg <logfile> <pidfile> <cmd...>
  local log="$1" pidfile="$2"; shift 2
  if have setsid; then
    ( cd "$BENCH_DIR" && setsid nohup "$@" > "$log" 2>&1 < /dev/null & echo $! > "$pidfile" )
  else
    ( cd "$BENCH_DIR" && nohup "$@" > "$log" 2>&1 < /dev/null & echo $! > "$pidfile" )
  fi
}

start_serve() {
  if bench_up; then ok "الموقع شغال على $PORT"; return 0; fi
  launch_bg /tmp/bench-serve.log /tmp/bench.pid bench serve --port "$PORT" --noreload --site "$SITE"
  for _ in $(seq 1 40); do
    bench_up && { ok "bench serve اشتغل على $PORT (pid $(cat /tmp/bench.pid 2>/dev/null))"; return 0; }
    sleep 3
  done
  warn "bench serve اشتغل بس $PORT لسه مش بيرد — شوف /tmp/bench-serve.log"
  return 1
}

start_worker() {
  if pgrep -f "frappe.utils.background_jobs" >/dev/null 2>&1; then ok "worker شغال"; return 0; fi
  launch_bg /tmp/bench-worker.log /tmp/bench-worker.pid bench --site "$SITE" worker
  ok "worker اشتغل (pid $(cat /tmp/bench-worker.pid 2>/dev/null))"
}

start_schedule() {
  if pgrep -f "frappe.utils.scheduler" >/dev/null 2>&1; then ok "scheduler شغال"; return 0; fi
  launch_bg /tmp/bench-schedule.log /tmp/bench-schedule.pid bench --site "$SITE" schedule
  ok "scheduler اشتغل (pid $(cat /tmp/bench-schedule.pid 2>/dev/null))"
}

start_bench() {
  have bench || { warn "أمر bench مش موجود في PATH — شغّل: bash .devcontainer/setup-demo.sh"; return 1; }
  [ -d "$BENCH_DIR" ] || { warn "مفيش bench في $BENCH_DIR — شغّل: bash .devcontainer/setup-demo.sh"; return 1; }
  if [ ! -d "$BENCH_DIR/apps/frappe" ]; then
    warn "الـbench ناقص (مفيش $BENCH_DIR/apps/frappe) — شغّل: bash .devcontainer/setup-demo.sh"
    return 1
  fi
  start_serve || true
  start_worker || warn "worker فشل — شوف /tmp/bench-worker.log"
  start_schedule || warn "scheduler فشل — شوف /tmp/bench-schedule.log"
}

if [ "$START_ONLY" = 1 ]; then
  # بعد ما الـCodespace يرجع من suspend: MariaDB وRedis بيفضلوا واقفين،
  # وأي صفحة بتطلع traceback. فبنقومهم بالترتيب قبل أي حاجة تخص bench.
  say "start-only: MariaDB ثم Redis (13000/11000) ثم bench"
  if start_mariadb; then ok "MariaDB شغال"; else warn "MariaDB مش شغال — أي صفحة هتطلع traceback"; fi
  start_redis || warn "Redis فيه بورت مش شغال"
  fix_apps_txt
  if have redis-cli; then
    for _p in $REDIS_PORTS; do redis_ping "$_p" && ok "redis:$_p" || warn "redis:$_p واقف"; done
  fi
  start_bench || true
  say "خلص: $(date -Is)"
  exit 0
fi

say "0) إعداد Codespace لـERPNext — الريبو: $REPO"
echo "  اللوج: $LOG"
clean_repo_root

# ---------------------------------------------------------------- 1) الحزم
say "1) حزم النظام"
sudo apt-get update -qq || warn "apt-get update فيه مشكلة، هنكمّل"
sudo apt-get install -y -qq \
  mariadb-server mariadb-client libmariadb-dev \
  redis-server wkhtmltopdf libxrender1 libxext6 fontconfig \
  cron pkg-config build-essential python3-dev libffi-dev libssl-dev libjpeg-dev zlib1g-dev \
  git curl ca-certificates \
  || die "تثبيت الحزم فشل"
ok "الحزم اتثبتت"

# bench بيفحص وجود /usr/bin/crontab وقت bench init، فلو مش موجود بيوقف
sudo service cron start >/dev/null 2>&1 || sudo cron >/dev/null 2>&1 || true
if have crontab; then
  ok "crontab موجود: $(command -v crontab)"
else
  warn "crontab مش موجود — bench init ممكن يشتكي منه؛ هنكمّل ونسجّله"
fi

# فحص سريع للأدوات اللي bench/erpnext محتاجينها (تحذير بس، مش وقف)
missing=""
for bin in git curl mariadb mariadb-admin redis-server wkhtmltopdf crontab; do
  have "$bin" || missing="$missing $bin"
done
if [ -n "$missing" ]; then warn "أدوات ناقصة:$missing"; else ok "كل الأدوات المطلوبة موجودة"; fi

# ---------------------------------------------------------------- 2) الخدمات
say "2) MariaDB و Redis"
start_mariadb || die "MariaDB مش راضي يقوم"
ok "MariaDB شغال"
start_redis || warn "Redis فيه بورت مش شغال — bench محتاجه على 13000 و11000"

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
# bench سليم = فيه Procfile (bench start بيقراه) + apps/frappe. مجرد وجود المجلد مش دليل.
bench_ok() { [ -f "$BENCH_DIR/Procfile" ] && [ -d "$BENCH_DIR/apps/frappe" ]; }

if bench_ok; then
  ok "الـbench موجود وسليم (Procfile + apps/frappe)"
elif [ -d "$BENCH_DIR" ]; then
  broken="$BENCH_DIR.broken-$(date +%Y%m%d-%H%M%S)"
  warn "المجلد $BENCH_DIR موجود بس ناقص (مفيش Procfile أو apps/frappe) — بننقله لـ$broken ونعمل bench جديد"
  mv "$BENCH_DIR" "$broken" || die "مش قادر أنقل الـbench الناقص لـ$broken"
  ok "الـbench الناقص اتنقل لـ$broken (مش اتمسح)"
fi
if ! bench_ok; then
  TO 2400 bench init --frappe-branch version-15 --python "$PY" "$BENCH_DIR" || die "bench init فشل أو خلص وقته (40 دقيقة)"
  bench_ok || die "bench init خلص بس لسه مفيش Procfile في $BENCH_DIR — شوف /tmp/setup-demo.log"
  ok "bench init خلص"
fi
cd "$BENCH_DIR" || die "مش قادر أدخل $BENCH_DIR"

# ---------------------------------------------------------------- 5) التطبيقات
say "5) التطبيقات"
[ -d apps/erpnext ] || TO 1800 bench get-app --branch version-15 erpnext || warn "get-app erpnext فشل"
[ -d apps/erpnext ] && ok "erpnext موجود"
[ -d apps/hrms ] || TO 900 bench get-app --branch version-15 https://github.com/frappe/hrms || warn "get-app hrms فشل"
[ -d apps/hrms ] && ok "hrms موجود"

fix_apps_txt
ok "apps.txt: $(tr '\n' ' ' < sites/apps.txt)"

# تطبيقات التخصيصات: كل مجلد في customizations/apps (plex_theme, accounting_extras,
# easyorders_bridge, eta_compliance, shipping_custody) — نسخ + pip install -e + apps.txt
APP_SRC="$REPO/customizations/apps"
CUSTOM_APPS=""
if [ -d "$APP_SRC" ]; then
  for dir in "$APP_SRC"/*/; do
    [ -d "$dir" ] || continue
    app="$(basename "$dir")"
    case "$app" in .*|__*) continue ;; esac
    CUSTOM_APPS="$CUSTOM_APPS $app"
    if [ -d "apps/$app" ]; then
      ok "$app موجود في apps/"
      continue
    fi
    cp -r "$dir" "apps/$app" || { warn "نسخ $app فشل — هنكمّل"; continue; }
    rm -rf "apps/$app/.git"
    if have uv; then uv pip install -e "apps/$app" --python env/bin/python >/dev/null 2>&1; fi
    env/bin/pip install -e "apps/$app" >/dev/null 2>&1 || warn "pip install -e $app فشل — هنكمّل"
    fix_apps_txt
    grep -qx "$app" sites/apps.txt || echo "$app" >> sites/apps.txt
    ok "$app اتنسخ من الريبو"
  done
else
  warn "مفيش مجلد $APP_SRC — مفيش تطبيقات تخصيصات هتتركب"
fi
fix_apps_txt
ok "تطبيقات التخصيصات:$CUSTOM_APPS"
ok "apps.txt: $(tr '\n' ' ' < sites/apps.txt)"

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

# erpnext الأول، وبعده hrms، وبعدهم كل تطبيقات التخصيصات — كل واحد بأمره
INSTALL_APPS="erpnext hrms$CUSTOM_APPS"
for app in $INSTALL_APPS; do
  [ -d "apps/$app" ] || { warn "$app مش موجود في apps/ — اتخطى"; continue; }
  if bench --site "$SITE" list-apps 2>/dev/null | cut -d' ' -f1 | grep -qx "$app"; then
    ok "$app مركّب على الموقع"
  else
    TO 1800 bench --site "$SITE" install-app "$app" || { warn "install-app $app فشل — هنكمّل بالباقي"; continue; }
    ok "$app اتركب"
  fi
done
fix_apps_txt
ok "تطبيقات الموقع: $(bench --site "$SITE" list-apps 2>/dev/null | tr '\n' ' ')"

# ---------------------------------------------------------------- 7) التخصيصات
say "7) migrate وتخصيصات plex_theme"
# Server Scripts بتقرا الإعداد من common_site_config (global)، مش من site_config.
# لو حطيته في site_config بس، أي Server Script بيرجع ServerScriptNotEnabled.
bench set-config -g server_script_enabled 1 >/dev/null 2>&1 \
  && ok "server_script_enabled = 1 في common_site_config" \
  || warn "مقدرتش أضبط server_script_enabled في common_site_config"
bench --site "$SITE" set-config server_script_enabled 1 >/dev/null 2>&1 || true
TO 1200 bench --site "$SITE" migrate || warn "migrate رجع بخطأ — شوف اللوج"

bench --site "$SITE" execute plex_theme.setup.run \
  --kwargs "{\"repo_dir\": \"$REPO/customizations\"}" \
  || warn "plex_theme.setup.run فشل — التخصيصات ناقصة"

bench --site "$SITE" execute plex_theme.guide.refresh \
  --kwargs "{\"repo_dir\": \"$REPO/customizations\"}" \
  || warn "plex_theme.guide.refresh فشل"

# وحدات القياس: من غيرها أي صنف جديد بيفشل بـ
# «Could not find Default Unit of Measure: Nos» (الـfixtures مش بتتحمّل على كل سايت)
# البيانات الأساسية: مجموعات العملاء + المناطق + وحدات القياس
bench --site "$SITE" execute plex_theme.setup.masters \
  || warn "إنشاء البيانات الأساسية (Customer Group / Territory / UOM) فشل — شوف اللوج"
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
say "9) تشغيل السيرفر على $PORT"
fix_apps_txt
ok "apps.txt: $(tr '\n' ' ' < "$BENCH_DIR/sites/apps.txt" 2>/dev/null)"
start_mariadb >/dev/null 2>&1 || true
start_bench || true

say "خلص: $(date -Is)"
cat <<MSG

  الموقع:  http://localhost:$PORT
  الدخول:  Administrator / $ADMIN_PASS
  دليل التكامل: التكاملات ← إيزي أوردرز ← «دليل التكامل للمبرمج» (أو /app/integration-guide)
  اللوج:   $LOG  ·  /tmp/bench-serve.log  ·  /tmp/bench-worker.log  ·  /tmp/bench-schedule.log

MSG
