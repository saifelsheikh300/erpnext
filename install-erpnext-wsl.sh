#!/usr/bin/env bash
# ============================================================================
#  ERPNext v15 + easyorders_bridge على أوبونتو جوه WSL2 على ويندوز
#  التشغيل:   bash ~/install-erpnext-wsl.sh
#
#  السكربت ده بيعمل نفس اللي في README.md بالظبط، بس بأمر واحد.
#  آمن إنك تشغّله تاني: لو وقف في أي مرحلة، شغّله تاني وهو بيكمّل من مكانه.
#
#  من غير hrms (مش متوافق مع نسخة ERPNext دي، وبيكسر الموقع).
#  المصادر بتتجاب ZIP من جيت هاب (الطريقة اللي نجحت)، مش git clone.
# ============================================================================

if [ -z "${BASH_VERSION:-}" ]; then
  echo "شغّل الملف بـ bash مش sh:   bash install-erpnext-wsl.sh"
  exit 1
fi

set -Eeuo pipefail

SITE="site1.local"
BRANCH="version-15"
BENCH_DIR="$HOME/frappe/frappe-bench"
SRC="$HOME/src"
ZIPDIR="$HOME/zips"
PW_FILE="$HOME/erpnext-passwords.txt"
BENCH_BIN="$HOME/.local/bin"
REPO_OWNER="saifelsheikh300"
REPO_NAME="erpnext"
TOTAL=15
FUNNEL_URL=""
FUNNEL_TARGET_OK=1
FUNNEL_DNS_RESOLVED="unknown"
STAGE="0/$TOTAL  البداية"
BENCH_REDIS_QUEUE_STARTED=0
BENCH_REDIS_CACHE_STARTED=0

say()  { echo; echo "════════════════════════════════════════════════════════"; echo "  $*"; echo "════════════════════════════════════════════════════════"; }
ok()   { echo "  ✔ $*"; }
warn() { echo "  ⚠ $*"; }
info() { echo "    $*"; }

backup_summary() {
  local output json
  output="$(cd "$BENCH_DIR" && bench --site "$SITE" execute accounting_extras.backup.get_settings 2>/dev/null)" || { echo "غير متاح"; return 0; }
  json="$(printf '%s\n' "$output" | sed -n 's/^ERP_BACKUP_SETTINGS=//p' | tail -n 1)"
  [ -n "$json" ] || { echo "غير متاح"; return 0; }
  python3 - "$json" <<'PYBACKUPSUMMARY'
import json, sys
x = json.loads(sys.argv[1])
enabled = "مفعّل" if x.get("enabled") else "متوقف"
last = x.get("last_successful_backup") or "لم يحدث بعد"
print(f"{enabled}، {x.get('backup_time')} بتوقيت {x.get('backup_timezone')}، كل {x.get('interval_hours')} ساعة، الاحتفاظ بـ{x.get('backup_count')}، آخر نجاح: {last}")
PYBACKUPSUMMARY
}

check_funnel_dns() {
  local funnel_host cert_dir cert_rc
  FUNNEL_DNS_RESOLVED="unknown"
  [ -n "$FUNNEL_URL" ] || return 0
  funnel_host="${FUNNEL_URL#https://}"
  funnel_host="${funnel_host%%/*}"

  if ! command -v getent >/dev/null 2>&1; then
    FUNNEL_DNS_RESOLVED=0
    warn "أمر getent مش موجود؛ ما قدرتش أتحقق من DNS، والرابط مطبوع في الملخص."
    return 0
  fi
  if getent hosts "$funnel_host" >/dev/null 2>&1; then
    FUNNEL_DNS_RESOLVED=1
    return 0
  fi

  FUNNEL_DNS_RESOLVED=0
  warn "اسم رابط Funnel لسه مش بيتحل؛ هجرّب تسجيل الشهادة مرة واحدة."
  if ! cert_dir="$(mktemp -d /tmp/erpnext-tailscale-cert.XXXXXX)"; then
    warn "تعذر تجهيز مجلد شهادة مؤقت خارج الريبو؛ استنى شوية وجرّب DNS تاني."
    return 0
  fi

  cert_rc=0
  (cd "$cert_dir" && sudo tailscale cert "$funnel_host") || cert_rc=$?
  if ! sudo rm -rf "$cert_dir"; then
    warn "تعذر تنظيف مجلد الشهادة المؤقت؛ راجع /tmp، وما فيش مفتاح اتحط في الريبو."
  fi
  if [ "$cert_rc" -ne 0 ]; then
    warn "تسجيل الشهادة ما نجحش؛ ممكن DNS ياخد وقت، والرابط موجود في الملخص لو احتجت تجربه بعدين."
  fi
  if getent hosts "$funnel_host" >/dev/null 2>&1; then
    FUNNEL_DNS_RESOLVED=1
  else
    warn "DNS لسه مش جاهز؛ استنى شوية قبل ما تجرّب الرابط من الموبايل."
  fi
  return 0
}

configure_tailscale_funnel() {
  local status_output installer_dir installer_path install_output install_rc
  local up_output up_rc login_url funnel_output funnel_rc funnel_host cert_dir cert_rc

  FUNNEL_URL=""
  FUNNEL_TARGET_OK=1
  FUNNEL_DNS_RESOLVED="unknown"

  # Funnel is a public Internet endpoint, so do not report it as ready when
  # this machine cannot reach Tailscale's service.
  if ! curl -fsS --connect-timeout 5 --max-time 10 -o /dev/null https://tailscale.com/install.sh 2>/dev/null; then
    warn "مش قادر أوصل بالإنترنت أو بموقع Tailscale؛ تخطيت إعداد الرابط الخارجي."
    return 0
  fi

  # Keep reruns safe: leave an existing Funnel alone, especially if it points
  # at a service other than this ERPNext instance.
  if command -v tailscale >/dev/null 2>&1; then
    status_output="$(sudo tailscale funnel status 2>&1 || true)"
    if printf '%s\n' "$status_output" | grep -Eiq 'Funnel on'; then
      FUNNEL_URL="$(printf '%s\n' "$status_output" | grep -Eo 'https://[^[:space:]]+' | head -n1 | sed -E 's/[),]+$//; s#/$##' || true)"
      if printf '%s\n' "$status_output" | grep -Fq 'proxy http://127.0.0.1:8000'; then
        check_funnel_dns
        ok "Tailscale Funnel شغال بالفعل على ERPNext؛ سيبت الإعداد زي ما هو."
        return 0
      fi
      FUNNEL_TARGET_OK=0
      warn "في Funnel شغال بإعداد مختلف؛ ما غيرتوش عشان ما أقطعش خدمة تانية."
      return 0
    fi
  fi

  if ! command -v tailscale >/dev/null 2>&1; then
    if ! installer_dir="$(mktemp -d /tmp/erpnext-tailscale-install.XXXXXX)"; then
      warn "تعذر تجهيز ملف تثبيت Tailscale المؤقت؛ هكمل من غير الرابط الخارجي."
      return 0
    fi
    installer_path="$installer_dir/install.sh"
    if ! curl -fsSL --connect-timeout 8 --max-time 60 https://tailscale.com/install.sh -o "$installer_path"; then
      if ! rm -rf "$installer_dir"; then
        warn "تعذر تنظيف ملف Tailscale المؤقت من /tmp."
      fi
      warn "تعذر تنزيل مثبت Tailscale؛ هكمل من غير الرابط الخارجي."
      return 0
    fi
    install_rc=0
    install_output="$(sudo sh "$installer_path" 2>&1)" || install_rc=$?
    printf '%s\n' "$install_output"
    if ! rm -rf "$installer_dir"; then
      warn "تعذر تنظيف ملف Tailscale المؤقت من /tmp."
    fi
    if [ "$install_rc" -ne 0 ]; then
      warn "تثبيت Tailscale فشل؛ هكمل باقي الملخص من غير الرابط الخارجي."
      return 0
    fi
    hash -r || true
    if ! command -v tailscale >/dev/null 2>&1; then
      warn "المثبت خلص لكن أمر tailscale مش ظاهر؛ هكمل باقي الملخص من غير الرابط الخارجي."
      return 0
    fi
  fi

  up_rc=0
  up_output="$(sudo tailscale up 2>&1)" || up_rc=$?
  printf '%s\n' "$up_output"
  login_url="$(printf '%s\n' "$up_output" | grep -Eo 'https://login\.tailscale\.com/[^[:space:]]+' | head -n1 | sed -E 's/[),]+$//' || true)"
  if [ -n "$login_url" ]; then
    echo
    echo "افتح الرابط ده في المتصفح وسجّل دخولك بحساب Google بتاع Tailscale:"
    echo "  $login_url"
    read -r -p "بعد ما تخلص تسجيل الدخول، ارجع هنا واضغط Enter عشان أكمل: " _ || true
  elif [ "$up_rc" -ne 0 ]; then
    warn "الاتصال بـTailscale فشل؛ راجع رسالة الخطأ والإنترنت، وهكمل باقي الملخص."
    return 0
  fi

  if ! status_output="$(sudo tailscale status 2>&1)"; then
    printf '%s\n' "$status_output"
    warn "Tailscale مش متصل بعد تسجيل الدخول؛ هكمل باقي الملخص من غير الرابط الخارجي."
    return 0
  fi
  if printf '%s\n' "$status_output" | grep -Eiq 'Tailscale is (stopped|starting up)|logged out|not logged in'; then
    warn "Tailscale لسه مش متصل؛ هكمل باقي الملخص من غير الرابط الخارجي."
    return 0
  fi

  funnel_rc=0
  funnel_output="$(sudo tailscale funnel --bg 8000 2>&1)" || funnel_rc=$?
  printf '%s\n' "$funnel_output"
  if [ "$funnel_rc" -ne 0 ]; then
    warn "تفعيل Tailscale Funnel فشل؛ لو الرسالة بتطلب تفعيله من لوحة Tailscale، وافق هناك ثم شغّل الأمر يدويًا. التثبيت نفسه مكتمل."
    return 0
  fi

  status_output="$(sudo tailscale funnel status 2>&1 || true)"
  FUNNEL_URL="$(printf '%s\n' "$status_output" | grep -Eo 'https://[^[:space:]]+' | head -n1 | sed -E 's/[),]+$//; s#/$##' || true)"
  if [ -z "$FUNNEL_URL" ] || ! printf '%s\n' "$status_output" | grep -Fq 'proxy http://127.0.0.1:8000'; then
    warn "الأمر انتهى لكن مش قادر أتأكد إن Funnel بيحوّل للمنفذ 8000؛ راجع sudo tailscale funnel status."
    FUNNEL_URL=""
    return 0
  fi

  check_funnel_dns
  ok "Tailscale Funnel اتظبط على المنفذ 8000."
}

cleanup_bench_redis() {
  if [ "$BENCH_REDIS_QUEUE_STARTED" = "1" ]; then
    redis-cli -p 11000 shutdown nosave >/dev/null 2>&1 || true
    sleep 1
    if redis-cli -p 11000 ping 2>/dev/null | grep -qx PONG; then
      warn "Redis اللي السكريبت شغّله لسه شغال على 11000."
    else
      BENCH_REDIS_QUEUE_STARTED=0
    fi
  fi
  if [ "$BENCH_REDIS_CACHE_STARTED" = "1" ]; then
    redis-cli -p 13000 shutdown nosave >/dev/null 2>&1 || true
    sleep 1
    if redis-cli -p 13000 ping 2>/dev/null | grep -qx PONG; then
      warn "Redis اللي السكريبت شغّله لسه شغال على 13000."
    else
      BENCH_REDIS_CACHE_STARTED=0
    fi
  fi
}

cleanup_on_exit() {
  cleanup_bench_redis
  if [ -n "${SUDO_KEEPALIVE:-}" ]; then
    kill "$SUDO_KEEPALIVE" 2>/dev/null || true
  fi
}
trap cleanup_on_exit EXIT

on_error() {
  local rc=$?
  echo
  echo "════════════════════════════════════════════════════════"
  echo "  ❌ وقفت في المرحلة: $STAGE"
  echo "     الأمر اللي فشل: $BASH_COMMAND"
  echo "     كود الخروج: $rc"
  echo
  echo "  شغّل السكربت تاني وهو هيكمّل من مكانه:"
  echo "     bash ~/install-erpnext-wsl.sh"
  echo
  echo "  ولو عايز تعملها بإيدك خطوة خطوة، نفس الشغل موجود في README.md،"
  echo "  والمحطة اللي انت فيها مكتوبة فوق جنب رقم المرحلة."
  echo "════════════════════════════════════════════════════════"
  exit "$rc"
}
trap on_error ERR

# ---------------------------------------------------------------- أدوات صغيرة
win_user() {
  local u=""
  if command -v cmd.exe >/dev/null 2>&1; then
    u="$(cmd.exe /c "echo %USERNAME%" 2>/dev/null | tr -d '\r' || true)"
  fi
  echo "${u:-}"
}

find_zip() { # $1 = file name ; يرجّع المسار لو موجود
  local name="$1" d
  for d in "$ZIPDIR" "$HOME/Downloads" "$SRC" "$HOME" /mnt/c/Users/*/Downloads; do
    if [ -f "$d/$name" ]; then echo "$d/$name"; return 0; fi
  done
  return 1
}

download_zip() { # $1 = url ; $2 = out
  curl -fL --http1.1 --retry 5 --retry-all-errors --retry-delay 3 --connect-timeout 20 -o "$2" "$1"
}

# ------------------------------------------------------- 0) فحص الجهاز
STAGE="0/$TOTAL  فحص الجهاز"
say "0/$TOTAL  فحص الجهاز"

if [ "$(id -u)" -eq 0 ]; then
  echo "متشغّلش السكربت بـ sudo أو كـ root. شغّله بمستخدمك العادي وهو هيطلب الباسورد لوحده."
  exit 1
fi
if grep -qi microsoft /proc/version 2>/dev/null; then ok "شغال جوه WSL"; else warn "مش شايف إن ده WSL، هنكمّل على مسؤوليتك"; fi

. /etc/os-release 2>/dev/null || true
ok "النظام: ${PRETTY_NAME:-unknown}"

MEM_GB=$(( $(awk '/MemTotal/{print $2}' /proc/meminfo) / 1024 / 1024 ))
if [ "$MEM_GB" -lt 7 ]; then warn "الرام المتاحة هنا ${MEM_GB} جيجا. محتاج 8 على الأقل (16 مريحة)"; else ok "الرام: ${MEM_GB} جيجا"; fi

FREE_GB=$(df -BG --output=avail "$HOME" | tail -1 | tr -dc '0-9')
if [ "$FREE_GB" -lt 15 ]; then warn "المساحة الفاضية ${FREE_GB} جيجا. محتاج 20 جيجا"; else ok "المساحة الفاضية: ${FREE_GB} جيجا"; fi

if ! curl -fsI --max-time 15 https://github.com >/dev/null 2>&1; then
  echo "مفيش نت أو GitHub مش متاح. اتأكد من الاتصال وشغّل السكربت تاني."
  exit 1
fi
ok "النت شغال"

if command -v systemctl >/dev/null 2>&1 && [ "$(ps -p 1 -o comm= 2>/dev/null)" = "systemd" ]; then
  ok "systemd شغال"
else
  warn "systemd مش شغال. التشغيل التلقائي في المرحلة 13/15 محتاج systemd."
  warn "شوف README، المحطة 2، سطر «لو ps -p 1 طبع init»."
fi

# ريبو التطبيق خاص، فبيتنزّل من المتصفح مرة واحدة. بنتأكد منه من الأول
# عشان السكربت ميقفش بعد نص ساعة ويطلب منك حاجة.
if [ ! -d "$SRC/$REPO_NAME-main/customizations/apps/easyorders_bridge" ]; then
  if ! find_zip "$REPO_NAME-main.zip" >/dev/null 2>&1; then
    echo
    echo "  ✋ قبل ما نبدأ، ناقص ملف واحد: $REPO_NAME-main.zip"
    echo "     ده ريبو التطبيق، وهو خاص، فبيتنزّل من المتصفح:"
    echo "     https://github.com/$REPO_OWNER/$REPO_NAME/archive/refs/heads/main.zip"
    echo "     افتح اللينك وانت داخل بحسابك، وحط الملف في مجلد Downloads،"
    echo "     وبعدها شغّل السكربت تاني."
    exit 1
  fi
fi

say "هنطلب منك باسورد sudo مرة واحدة"
sudo -v
( while true; do sleep 60; sudo -n true 2>/dev/null || exit; done ) >/dev/null 2>&1 &
SUDO_KEEPALIVE=$!

# ------------------------------------------------------- 1) الحزم
STAGE="1/$TOTAL  حزم النظام (زي المحطة 3 في README)"
say "1/$TOTAL  حزم النظام"
sudo apt-get update -y
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y \
  git curl ca-certificates build-essential pkg-config python3-dev libffi-dev \
  mariadb-server mariadb-client libmariadb-dev redis-server cron rclone procps util-linux
ok "الحزم الأساسية اتثبتت"

sudo DEBIAN_FRONTEND=noninteractive apt-get install -y wkhtmltopdf libxrender1 libxext6 fontconfig \
  || warn "wkhtmltopdf مش اتثبت، الطباعة PDF مش هتشتغل لحد ما تثبته"

# ------------------------------------------------------- 2) الخدمات
STAGE="2/$TOTAL  تشغيل MariaDB و Redis و cron"
say "2/$TOTAL  الخدمات"

start_svc() {
  if sudo systemctl enable --now "$1" >/dev/null 2>&1; then ok "$1 شغال (systemd)"
  elif sudo service "$1" start >/dev/null 2>&1; then ok "$1 شغال (service)"
  else warn "$1 مشتغلش، هنكمل ونشوف"; fi
}
start_svc mariadb
start_svc redis-server
start_svc cron
sleep 3
PERFORMANCE_SCRIPT="$SRC/$REPO_NAME-main/customizations/tune-performance.sh"
if [ -f "$PERFORMANCE_SCRIPT" ]; then
  if bash "$PERFORMANCE_SCRIPT"; then
    ok "إعداد أداء MariaDB اتظبط حسب ذاكرة الجهاز"
  else
    warn "تعذر تطبيق إعداد أداء MariaDB؛ راجع الرسالة فوق."
  fi
else
  warn "ملف ضبط الأداء مش موجود: $PERFORMANCE_SCRIPT"
fi

# Redis لازم يسمع على 6379
if redis-cli -p 6379 ping 2>/dev/null | grep -q PONG; then
  ok "Redis بيرد على 6379"
else
  warn "Redis مش بيرد على 6379، هنظبط المنفذ"
  if [ -f /etc/redis/redis.conf ]; then
    sudo cp /etc/redis/redis.conf /etc/redis/redis.conf.bak
    sudo sed -i 's/^[[:space:]]*port[[:space:]].*/port 6379/' /etc/redis/redis.conf
    sudo systemctl restart redis-server || true
    sleep 2
  fi
  if redis-cli -p 6379 ping 2>/dev/null | grep -q PONG; then ok "Redis بقى على 6379"; else warn "Redis لسه مش بيرد على 6379، كمّل وهنشوف"; fi
fi

# Redis بتاع bench مؤقت لخطوات التثبيت، من غير لمس Redis النظام على 6379.
ensure_bench_redis() {
  local port
  for port in 11000 13000; do
    if ! redis-cli -p "$port" ping 2>/dev/null | grep -qx PONG; then
      if redis-server --port "$port" --daemonize yes >/dev/null 2>&1; then
        if [ "$port" = "11000" ]; then
          BENCH_REDIS_QUEUE_STARTED=1
        else
          BENCH_REDIS_CACHE_STARTED=1
        fi
        sleep 1
      fi
    fi
    if redis-cli -p "$port" ping 2>/dev/null | grep -qx PONG; then
      ok "Redis بتاع bench شغال على $port"
    elif [ "$port" = "11000" ]; then
      warn "Redis Queue مش شغال. السبب: redis queue واقف على 11000."
    else
      warn "Redis بتاع bench واقف على 13000."
    fi
  done
}

# ------------------------------------------------------- 3) الباسوردات
STAGE="3/$TOTAL  الباسوردات (زي المحطة 4 في README)"
say "3/$TOTAL  الباسوردات"

if [ -s "$PW_FILE" ]; then
  ok "الباسوردات موجودة من تشغيل سابق في $PW_FILE"
else
  printf 'DBPASS=%s\nADMINPASS=%s\n' \
    "$(head -c12 /dev/urandom | base64 | tr -dc 'A-Za-z0-9')" \
    "$(head -c9 /dev/urandom | base64 | tr -dc 'A-Za-z0-9')" > "$PW_FILE"
  chmod 600 "$PW_FILE"
  ok "اتولّدوا باسوردين جداد في $PW_FILE"
fi
# shellcheck disable=SC1090
. "$PW_FILE"
[ -n "${DBPASS:-}" ] && [ -n "${ADMINPASS:-}" ] || { echo "ملف الباسوردات ناقص. امسح $PW_FILE وشغّل السكربت تاني."; exit 1; }
ok "الباسوردات محمّلة"

# ------------------------------------------------------- 4) MariaDB root
STAGE="4/$TOTAL  ضبط root بتاع MariaDB (زي المحطة 4 في README)"
say "4/$TOTAL  MariaDB"

if mariadb -u root -p"$DBPASS" -e "SELECT 1" >/dev/null 2>&1; then
  ok "الدخول بـ root شغال بالباسورد المحفوظ"
elif sudo mariadb -e "SELECT 1" >/dev/null 2>&1; then
  sudo mariadb -e "DELETE FROM mysql.user WHERE User=''; ALTER USER 'root'@'localhost' IDENTIFIED VIA mysql_native_password USING PASSWORD('$DBPASS'); FLUSH PRIVILEGES;"
  if mariadb -u root -p"$DBPASS" -e "SELECT 1" >/dev/null 2>&1; then
    ok "باسورد root اتظبط"
  else
    echo "اتظبط الباسورد بس مش قادر أدخل بيه. شغّل السكربت تاني."
    exit 1
  fi
else
  warn "مش قادر أدخل على MariaDB. ده معناه إن root عنده باسورد قديم من تثبيت سابق."
  info "هصفّر الباسورد بطريقة skip-grant-tables، وبعدها أحط الباسورد الجديد."
  mariadb_service_action() {
    local action="$1"
    if command -v systemctl >/dev/null 2>&1 && [ "$(ps -p 1 -o comm= 2>/dev/null || true)" = "systemd" ]; then
      sudo systemctl "$action" mariadb
    else
      sudo service mariadb "$action"
    fi
  }
  wait_for_mariadb_stopped() {
    local attempt
    for attempt in $(seq 1 30); do
      if ! pgrep -x mysqld_safe >/dev/null 2>&1 && ! pgrep -x mariadbd >/dev/null 2>&1 && ! pgrep -x mysqld >/dev/null 2>&1; then
        return 0
      fi
      sleep 1
    done
    return 1
  }
  mariadb_service_action stop || true
  if ! wait_for_mariadb_stopped; then
    echo "MariaDB لسه شغال بعد أمر الإيقاف؛ مش هبدأ skip-grant-tables على سوكيت مشغول. راجع service mariadb status وجرّب تاني."
    exit 1
  fi
  sudo mysqld_safe --skip-grant-tables --skip-networking >/dev/null 2>&1 &
  RECOVERY_MYSQL_PID=$!
  sleep 6
  sudo mariadb -e "FLUSH PRIVILEGES; ALTER USER 'root'@'localhost' IDENTIFIED VIA mysql_native_password USING PASSWORD('$DBPASS');" || {
    sudo pkill mysqld_safe || true
    sudo pkill mariadbd || true
    sudo pkill mysqld || true
    if wait_for_mariadb_stopped; then mariadb_service_action start || true; fi
    echo "مش قادر أصفّر باسورد MariaDB. شوف README، المحطة 4، قسم «تصفير باسورد root»."
    exit 1
  }
  sudo pkill mysqld_safe || true
  sudo pkill mariadbd || true
  sudo pkill mysqld || true
  wait "$RECOVERY_MYSQL_PID" 2>/dev/null || true
  if ! wait_for_mariadb_stopped; then
    echo "عملية MariaDB المؤقتة لسه شغالة؛ مش هبدأ الخدمة فوقها. راجع العمليات وجرّب تاني."
    exit 1
  fi
  mariadb_service_action start
  sleep 3
  if mariadb -u root -p"$DBPASS" -e "SELECT 1" >/dev/null 2>&1; then
    ok "باسورد root اتصفّر واتظبط"
  else
    echo "لسه مش قادر أدخل بـ root. شوف README، المحطة 4."
    exit 1
  fi
fi

# ------------------------------------------------------- 5) node و yarn
STAGE="5/$TOTAL  node 18 و yarn (زي المحطة 5 في README)"
say "5/$TOTAL  node و yarn"
export NVM_DIR="$HOME/.nvm"
if [ ! -s "$NVM_DIR/nvm.sh" ]; then
  curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh | bash
fi
if [ ! -s "$NVM_DIR/nvm.sh" ]; then
  echo "مش قادر أثبّت nvm (تحميل مقطوع غالبًا). شغّل السكربت تاني، ولو بتتكرر شوف README المحطة 5."
  exit 1
fi
. "$NVM_DIR/nvm.sh"
nvm install 18 >/dev/null
nvm use 18 >/dev/null
ok "node $(node -v)"
npm install -g yarn >/dev/null 2>&1
ok "yarn $(yarn --version)"

# ------------------------------------------------------- 6) uv و bench
STAGE="6/$TOTAL  uv و bench (زي المحطة 6 في README)"
say "6/$TOTAL  uv و bench"
if [ ! -x "$BENCH_BIN/uv" ]; then
  curl -LsSf https://astral.sh/uv/install.sh | sh
fi
export PATH="$BENCH_BIN:$PATH"
ok "uv $(uv --version)"

if ! command -v bench >/dev/null 2>&1; then
  uv tool install frappe-bench
fi
touch "$HOME/.bashrc"
PATH_LINE='export PATH="'$BENCH_BIN':$PATH"'
if ! grep -Fqx "$PATH_LINE" "$HOME/.bashrc"; then
  printf '%s\n' "$PATH_LINE" >> "$HOME/.bashrc"
fi
export PATH="$BENCH_BIN:$PATH"
if command -v bench >/dev/null 2>&1; then
  ok "bench $(bench --version)"
else
  warn "bench مش ظاهر بعد التثبيت. السبب: bench مش موجود في $BENCH_BIN أو المسار مش في PATH. الحل: اتأكد إن bench اتثبت وإن المسار موجود في PATH، وبعدها افتح شباك تيرمنال جديد."
fi

if [ -z "$(git config --global user.name 2>/dev/null || true)" ]; then
  git config --global user.name "$USER"
  ok "git user.name اتظبط على $USER"
fi
if [ -z "$(git config --global user.email 2>/dev/null || true)" ]; then
  git config --global user.email "$USER@localhost"
  ok "git user.email اتظبط على $USER@localhost"
fi

# ------------------------------------------------------- 7) المصادر
STAGE="7/$TOTAL  تنزيل frappe و erpnext (زي المحطة 7 في README)"
say "7/$TOTAL  المصادر"

ensure_repo() { # $1 = اسم الريبو عند frappe
  local name="$1"
  local dir="$SRC/$name"
  local zipname="$name-$BRANCH.zip"
  local url="https://codeload.github.com/frappe/$name/zip/refs/heads/$BRANCH"

  if [ -d "$dir/.git" ] && [ "$(git -C "$dir" branch --show-current 2>/dev/null)" = "$BRANCH" ]; then
    ok "$name جاهز من تشغيل سابق في $dir"
    return 0
  fi
  rm -rf "$dir"
  mkdir -p "$SRC" "$ZIPDIR"

  local zip=""
  if zip="$(find_zip "$zipname")"; then
    ok "لقيت $zipname في $zip"
  else
    info "بننزّل $zipname من جيت هاب..."
    if download_zip "$url" "$ZIPDIR/$zipname"; then
      zip="$ZIPDIR/$zipname"
      ok "اتنزّل ($(du -h "$zip" | cut -f1))"
    else
      rm -f "$ZIPDIR/$zipname"
      echo
      echo "  ✋ مش قادر أنزّل $name من الشبكة عندك."
      echo "     نزّله من المتصفح على ويندوز من اللينك ده:"
      echo "     $url"
      echo "     حطه في مجلد Downloads، وبعدها شغّل السكربت تاني وهو هيكمّل."
      exit 1
    fi
  fi

  python3 -m zipfile -e "$zip" "$SRC"
  rm -rf "$dir"
  mv "$SRC/$name-$BRANCH" "$dir"
  git -C "$dir" init -q
  git -C "$dir" add -A
  git -C "$dir" commit -qm "$name $BRANCH"
  git -C "$dir" branch -M "$BRANCH"
  ok "$name جاهز في $dir"
}

ensure_repo frappe
ensure_repo erpnext

# ريبو التطبيق (خاص، فبيتنزّل من المتصفح)
APP_REPO_DIR="$SRC/$REPO_NAME-main"
if [ -d "$APP_REPO_DIR/customizations/apps/easyorders_bridge" ]; then
  ok "ريبو التطبيق موجود من تشغيل سابق"
else
  mkdir -p "$SRC"
  APP_ZIP_NAME="$REPO_NAME-main.zip"
  if APP_ZIP="$(find_zip "$APP_ZIP_NAME")"; then
    ok "لقيت $APP_ZIP_NAME في $APP_ZIP"
    python3 -m zipfile -e "$APP_ZIP" "$SRC"
    ok "اتفكّ في $APP_REPO_DIR"
  else
    echo
    echo "  ✋ ريبو التطبيق خاص، فمحتاج تنزّله من المتصفح مرة واحدة:"
    echo "     https://github.com/$REPO_OWNER/$REPO_NAME/archive/refs/heads/main.zip"
    echo "     افتح اللينك وانت داخل بحسابك، وحط الملف $APP_ZIP_NAME في Downloads."
    echo "     بعدها شغّل السكربت تاني وهو هيكمّل من هنا."
    exit 1
  fi
fi

# ------------------------------------------------------- 8) bench init
STAGE="8/$TOTAL  bench init (زي المحطة 8 في README)"
say "8/$TOTAL  bench init"
mkdir -p "$HOME/frappe"
export PATH="$BENCH_BIN:$PATH"
PYFLAG="${PYFLAG:-}"

# Python.h لازم يكون موجود، وإلا hiredis مش هيتبني وbench init يفشل بكود غريب
PY_HAS_HEADERS='import sysconfig,os;print(os.path.exists(os.path.join(sysconfig.get_paths()["include"],"Python.h")))'
PYTHON_FOR_ENV="${PYFLAG#--python }"
PYTHON_FOR_ENV="${PYTHON_FOR_ENV:-python3}"
if [ "$("$PYTHON_FOR_ENV" -c "$PY_HAS_HEADERS" 2>/dev/null)" != "True" ]; then
  warn "ناقص python3-dev (ملف Python.h)، بثبّته قبل bench init"
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y python3-dev build-essential pkg-config || true
  if [ "$("$PYTHON_FOR_ENV" -c "$PY_HAS_HEADERS" 2>/dev/null)" != "True" ]; then
    echo
    echo "  ❌ لسه Python.h مش موجود في $PYTHON_FOR_ENV."
    echo "     شغّل: sudo apt-get install -y python3-dev build-essential"
    echo "     وبعدها شغّل السكربت تاني، وهو هيكمّل من هنا."
    exit 1
  fi
  ok "python3-dev اتثبت و Python.h موجود"
fi

bench_healthy() {
  [ -x "$BENCH_DIR/env/bin/python" ] && "$BENCH_DIR/env/bin/python" -c "import frappe" >/dev/null 2>&1
}

if bench_healthy; then
  ok "الـbench موجود وسليم في $BENCH_DIR"
else
  if [ -e "$BENCH_DIR" ]; then
    BROKEN_BENCH_DIR="${BENCH_DIR}.broken.$(date +%Y%m%d_%H%M%S).$$"
    warn "مجلد bench من محاولة قديمة ناقص؛ هننقله زي ما هو إلى $BROKEN_BENCH_DIR ونبني واحدًا جديدًا من غير مسح بياناته."
    if ! mv -- "$BENCH_DIR" "$BROKEN_BENCH_DIR"; then
      echo "تعذر حفظ المجلد القديم في $BROKEN_BENCH_DIR؛ أوقف التثبيت من غير مسح أي بيانات."
      exit 1
    fi
  fi
  BACKUP_FLAG=""
  command -v crontab >/dev/null 2>&1 || BACKUP_FLAG="--no-backups"
  cd "$HOME/frappe"
  INIT_LOG="$HOME/frappe/bench-init.log"
  if bench init --frappe-path "$SRC/frappe" --frappe-branch "$BRANCH" $BACKUP_FLAG $PYFLAG "$BENCH_DIR" 2>&1 | tee "$INIT_LOG"; then
    ok "الـbench اتعمل"
  else
    echo
    if grep -q 'Python\.h' "$INIT_LOG"; then
      echo "  ❌ ناقص python3-dev. شغّل: sudo apt-get install -y python3-dev build-essential، وبعدها شغّل السكربت تاني."
    elif grep -q "No module named 'frappe'" "$INIT_LOG"; then
      echo "  ❌ الـbench ناقص من محاولة سابقة. امسحه: rm -rf $HOME/frappe/frappe-bench، وبعدها شغّل السكربت تاني."
    else
      echo "  ❌ bench init فشل. آخر 30 سطر من اللوج:"
      tail -30 "$INIT_LOG"
    fi
    echo "  اللوج الكامل: $INIT_LOG"
    exit 1
  fi
fi
cd "$BENCH_DIR"

# ------------------------------------------------------- 9) الموقع
STAGE="9/$TOTAL  إنشاء الموقع (زي المحطة 9 في README)"
say "9/$TOTAL  الموقع $SITE"
site_healthy() {
  [ -f "sites/$SITE/site_config.json" ] && bench --site "$SITE" list-apps >/dev/null 2>&1
}

if site_healthy; then
  ok "الموقع موجود وسليم"
elif [ -d "sites/$SITE" ]; then
  warn "فيه مجلد للموقع من محاولة سابقة بس مش سليم (مش بيرد على bench)"
  echo
  echo "  امسحه بالأمر ده، وبعدها شغّل السكربت تاني وهو هيكمّل من هنا:"
  echo "     cd $BENCH_DIR && bench --site $SITE drop-site --force --db-root-password \"$DBPASS\""
  exit 1
else
  bench new-site "$SITE" --db-root-password "$DBPASS" --admin-password "$ADMINPASS" --set-default
  ok "الموقع اتعمل"
fi
bench use "$SITE" >/dev/null 2>&1 || true

# ------------------------------------------------------- 10) erpnext
STAGE="10/$TOTAL  تركيب erpnext (زي المحطة 10 في README)"
say "10/$TOTAL  erpnext"

addapp() {
  if ! grep -qx "$1" sites/apps.txt 2>/dev/null; then
    if [ -s sites/apps.txt ] && [ -n "$(tail -c1 sites/apps.txt)" ]; then echo >> sites/apps.txt; fi
    echo "$1" >> sites/apps.txt
  fi
}
installed() { bench --site "$SITE" list-apps 2>/dev/null | cut -d' ' -f1 | grep -qx "$1"; }

check_auto_item_code() {
  local check key
  if ! check="$(bench --site "$SITE" execute plex_theme.setup.check 2>&1)"; then
    warn "فحص التكويد التلقائي فشل؛ راجع إن plex_theme وcustomizations/install_customizations.sh اتركبوا."
    return 0
  fi
  if ! printf '%s\n' "$check" | grep -Eq "['\"]server_script_enabled['\"][[:space:]]*:[[:space:]]*1([,}]|[[:space:]]|$)"; then
    warn "التكويد التلقائي مش مفعّل: Server Scripts مقفولة أو فحص plex_theme مش سليم."
    return 0
  fi
  for key in app_installed field_item_group_code field_item_code_mode server_script client_script_item client_script_item_group; do
    if ! printf '%s\n' "$check" | grep -Eq "['\"]${key}['\"][[:space:]]*:[[:space:]]*(True|true)([,}]|[[:space:]]|$)"; then
      warn "التكويد التلقائي مش مكتمل: العنصر ${key} مش متأكد إنه مفعّل."
      return 0
    fi
  done
  if ! printf '%s\n' "$check" | grep -Eq "['\"]groups_without_code['\"][[:space:]]*:[[:space:]]*\[\]"; then
    warn "فيه مجموعة أصناف من غير كود؛ راجع نتيجة plex_theme.setup.check قبل الاعتماد على التكويد التلقائي."
    return 0
  fi
  ok "التكويد التلقائي مفعّل: الحقول والسكربتات موجودة ومجموعات الأصناف كلها متكوّدة."
}

if [ ! -d "apps/erpnext" ]; then
  bench get-app --branch "$BRANCH" "$SRC/erpnext"
fi
addapp erpnext
ensure_bench_redis
if installed erpnext; then ok "erpnext مركّب على $SITE"; else bench --site "$SITE" install-app erpnext; ok "erpnext اتركب"; fi

# ------------------------------------------------------- 11) التطبيق + الأنيميشن
STAGE="11/$TOTAL  easyorders_bridge وأنيميشن القائمة (زي المحطة 11 في README)"
say "11/$TOTAL  easyorders_bridge"

APP_SRC="$SRC/$REPO_NAME-main/customizations/apps/easyorders_bridge"
if [ ! -d "$APP_SRC" ]; then
  echo "مش لاقي التطبيق في $APP_SRC. اتأكد إن الـZIP اتفك صح."
  exit 1
fi

if [ ! -f "apps/easyorders_bridge/easyorders_bridge/hooks.py" ]; then
  rm -rf apps/easyorders_bridge
  cp -r "$APP_SRC" apps/easyorders_bridge
  ok "ملفات التطبيق اتحطت في apps/easyorders_bridge"
else
  ok "التطبيق موجود في apps/easyorders_bridge"
fi

uv pip install -e apps/easyorders_bridge --python env/bin/python >/dev/null
ok "مكاتب التطبيق اتثبتت"
addapp easyorders_bridge
ensure_bench_redis
if installed easyorders_bridge; then ok "easyorders_bridge مركّب"; else bench --site "$SITE" install-app easyorders_bridge; ok "easyorders_bridge اتركب"; fi

# ------------------------------------------------------- 11ب) accounting_extras
# تطبيق الشيكات وتوزيع الأرباح. بيتنسخ من الريبو نفسه، وكل خطوة بتتأكد الأول
# فإعادة تشغيل السكربت مش بتكرر حاجة.
ACCT_SRC="$SRC/$REPO_NAME-main/customizations/apps/accounting_extras"
if [ -d "$ACCT_SRC" ]; then
  if [ ! -f "apps/accounting_extras/accounting_extras/hooks.py" ]; then
    rm -rf apps/accounting_extras
    cp -r "$ACCT_SRC" apps/accounting_extras
    ok "ملفات accounting_extras اتحطت في apps/accounting_extras"
  else
    ok "accounting_extras موجود في apps/accounting_extras"
  fi
  uv pip install -e apps/accounting_extras --python env/bin/python >/dev/null
  addapp accounting_extras
  if installed accounting_extras; then ok "accounting_extras مركّب"; else bench --site "$SITE" install-app accounting_extras; ok "accounting_extras اتركب"; fi
else
  warn "التطبيق accounting_extras مش موجود في $ACCT_SRC — شوف customizations/apps في الريبو"
fi

# ------------------------------------------------------- 11ج) shipping_custody
# تطبيق شركات الشحن وتسويتها وعهدة المناديب. بيتنسخ من الريبو نفسه، وكل خطوة
# بتتأكد الأول فإعادة تشغيل السكربت مش بتكرر حاجة.
SHIP_SRC="$SRC/$REPO_NAME-main/customizations/apps/shipping_custody"
if [ -d "$SHIP_SRC" ]; then
  if [ ! -f "apps/shipping_custody/shipping_custody/hooks.py" ]; then
    rm -rf apps/shipping_custody
    cp -r "$SHIP_SRC" apps/shipping_custody
    ok "ملفات shipping_custody اتحطت في apps/shipping_custody"
  else
    ok "shipping_custody موجود في apps/shipping_custody"
  fi
  uv pip install -e apps/shipping_custody --python env/bin/python >/dev/null
  addapp shipping_custody
  if installed shipping_custody; then ok "shipping_custody مركّب"; else bench --site "$SITE" install-app shipping_custody; ok "shipping_custody اتركب"; fi
else
  warn "التطبيق shipping_custody مش موجود في $SHIP_SRC — شوف customizations/apps في الريبو"
fi

# ------------------------------------------------------- 11د) eta_compliance
# تطبيق الفاتورة الإلكترونية المصرية. بيتنسخ من الريبو نفسه، وكل خطوة بتتأكد الأول
# فإعادة تشغيل السكربت مش بتكرر حاجة.
ETA_SRC="$SRC/$REPO_NAME-main/customizations/apps/eta_compliance"
if [ -d "$ETA_SRC" ]; then
  if [ ! -f "apps/eta_compliance/eta_compliance/hooks.py" ]; then
    rm -rf apps/eta_compliance
    cp -r "$ETA_SRC" apps/eta_compliance
    ok "ملفات eta_compliance اتحطت في apps/eta_compliance"
  else
    ok "eta_compliance موجود في apps/eta_compliance"
  fi
  uv pip install -e apps/eta_compliance --python env/bin/python >/dev/null
  addapp eta_compliance
  ensure_bench_redis
  if installed eta_compliance; then ok "eta_compliance مركّب"; else bench --site "$SITE" install-app eta_compliance; ok "eta_compliance اتركب"; fi
else
  warn "التطبيق eta_compliance مش موجود في $ETA_SRC — شوف customizations/apps في الريبو"
fi

# تفعيل التكويد التلقائي وباقي تخصيصات المخزون. السكربت نفسه يثبّت plex_theme
# ويحمّل الحقول وسكربتات الصنف ومجموعات الأصناف والترجمات بشكل آمن لإعادة التشغيل.
CUSTOMIZATIONS_SCRIPT="$SRC/$REPO_NAME-main/customizations/install_customizations.sh"
if [ -f "$CUSTOMIZATIONS_SCRIPT" ]; then
  bash "$CUSTOMIZATIONS_SCRIPT" "$SITE" "$BENCH_DIR"
else
  echo "ملف التخصيصات مش موجود: $CUSTOMIZATIONS_SCRIPT"
  echo "التثبيت مش مكتمل لأن التكويد التلقائي مش هيتفعّل. اتأكد إن $REPO_NAME-main.zip كامل من الريبو وشغّل السكربت تاني."
  exit 1
fi

# أنيميشن القائمة الجانبية: الملفين جايين مع التطبيق من الريبو
JS_FILE="apps/easyorders_bridge/easyorders_bridge/public/js/sidebar_animation.bundle.js"
CSS_FILE="apps/easyorders_bridge/easyorders_bridge/public/css/sidebar_animation.bundle.css"
HOOKS_FILE="apps/easyorders_bridge/easyorders_bridge/hooks.py"
if [ -f "$JS_FILE" ] && [ -f "$CSS_FILE" ]; then
  ok "ملفات الأنيميشن موجودة في التطبيق"
  if grep -q 'sidebar_animation.bundle.js' "$HOOKS_FILE" 2>/dev/null; then
    ok "hooks.py فيه سطور الأنيميشن بالفعل"
  elif grep -q 'app_include_js' "$HOOKS_FILE" 2>/dev/null; then
    warn "hooks.py فيه app_include_js بالفعل، فمش هلمسه."
    warn "ضيف sidebar_animation.bundle.js و sidebar_animation.bundle.css للليستة اللي فيه."
  else
    printf '\napp_include_js = ["sidebar_animation.bundle.js"]\napp_include_css = ["sidebar_animation.bundle.css"]\n' >> "$HOOKS_FILE"
    ok "سطور الأنيميشن اتضافت في hooks.py"
  fi
else
  warn "ملفات الأنيميشن مش موجودة في التطبيق ($JS_FILE و $CSS_FILE)"
  warn "الموقع هيشتغل عادي، بس القائمة الجانبية مش هتتحرك."
fi

# ------------------------------------------------------- 12) migrate + build
STAGE="12/$TOTAL  migrate و build (زي المحطة 12 في README)"
say "12/$TOTAL  migrate و build"
cd "$BENCH_DIR"
ensure_bench_redis
bench --site "$SITE" migrate
BUILD_OK="تم"
if ! bench build; then
  BUILD_OK="فشل"
  warn "بناء الواجهة فشل، وغالبًا السبب نقص رام. كل حاجة تانية مركّبة."
  warn "بعد ما تقفل برامج تانية:  cd $BENCH_DIR && bench build"
fi
bench --site "$SITE" clear-cache
bench --site "$SITE" enable-scheduler
ok "migrate و clear-cache و scheduler خلصوا"

# ------------------------------------------------------- 13) التشغيل التلقائي
STAGE="13/$TOTAL  خدمة systemd (زي المحطة 13 في README)"
say "13/$TOTAL  التشغيل التلقائي"

cleanup_bench_redis
stop_stale_bench_redis() {
  local port attempt
  if sudo systemctl is-active --quiet erpnext 2>/dev/null; then
    return 0
  fi
  for port in 11000 13000; do
    if redis-cli -p "$port" ping 2>/dev/null | grep -qx PONG; then
      warn "هقفل Redis قديم على المنفذ $port لأن خدمة erpnext مش شغالة وbench start محتاج المنفذ."
      redis-cli -p "$port" shutdown nosave >/dev/null 2>&1 || true
      for attempt in $(seq 1 10); do
        if ! redis-cli -p "$port" ping 2>/dev/null | grep -qx PONG; then break; fi
        sleep 1
      done
      if redis-cli -p "$port" ping 2>/dev/null | grep -qx PONG; then
        warn "Redis لسه شغال على $port؛ مش هبدأ الخدمة فوقه."
        return 1
      fi
    fi
  done
}
if ! stop_stale_bench_redis; then
  exit 1
fi
UNIT_FILE="/etc/systemd/system/erpnext.service"
NODE_BIN="$(dirname "$(command -v node)")"
if [ -f "$UNIT_FILE" ] && grep -q "$BENCH_DIR" "$UNIT_FILE"; then
  ok "ملف الخدمة موجود بالفعل"
else
  sudo tee "$UNIT_FILE" >/dev/null <<UNIT_END
[Unit]
Description=ERPNext bench
After=network.target mariadb.service redis-server.service

[Service]
Type=simple
User=$USER
Environment=HOME=$HOME
Environment=PATH=$NODE_BIN:$BENCH_BIN:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
WorkingDirectory=$BENCH_DIR
ExecStart=/bin/bash -lc "bench start"
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
UNIT_END
  ok "ملف الخدمة اتكتب في $UNIT_FILE"
fi

sudo systemctl daemon-reload
SERVICE_START_TIME="$(date --iso-8601=seconds)"
sudo systemctl enable --now erpnext
sleep 30
if sudo systemctl is-active --quiet erpnext; then
  ok "الخدمة active بعد 30 ثانية"
else
  warn "الخدمة مش active بعد 30 ثانية. السبب المحتمل: Redis قديم على 11000 أو 13000، أو خطأ في MariaDB/bench؛ هكمل فحص الموقع وأعرض اللوج لو لسه فيه مشكلة."
fi

# ملف التشغيل مع ويندوز (يفتح WSL مخفي عند تسجيل الدخول)
DISTRO="${WSL_DISTRO_NAME:-Ubuntu-24.04}"
WINPROFILE="$(cmd.exe /c "echo %USERPROFILE%" 2>/dev/null | tr -d '\r' || true)"
if [ -n "$WINPROFILE" ] && command -v wslpath >/dev/null 2>&1; then
  STARTUP_DIR="$(wslpath "$WINPROFILE")/AppData/Roaming/Microsoft/Windows/Start Menu/Programs/Startup"
  if [ -d "$STARTUP_DIR" ]; then
    printf 'Set sh = CreateObject("WScript.Shell")\r\nsh.Run "wsl.exe -d %s -u root --exec sleep infinity", 0, False\r\n' "$DISTRO" \
      > "$STARTUP_DIR/start-erpnext-on-logon.vbs"
    ok "ملف التشغيل مع ويندوز اتحط في Startup (ديسترو: $DISTRO)"
  else
    warn "مجلد Startup مش موجود على ويندوز. حط الملف بإيدك من README، خطوة 57."
  fi
else
  warn "مش قادر أوصل لمجلد Startup على ويندوز. حط الملف بإيدك من README، خطوة 57."
fi

# فحص نهائي: الخدمة والموقع لازم يفضلوا شغالين قبل إعلان النجاح.
wait_for_site_200() {
  local deadline remaining timeout
  deadline=$((SECONDS + 60))
  remaining=0
  timeout=0
  SITE_HTTP_STATUS="000"
  while [ "$SECONDS" -lt "$deadline" ]; do
    remaining=$((deadline - SECONDS))
    if [ "$remaining" -lt 5 ]; then timeout="$remaining"; else timeout=5; fi
    [ "$timeout" -gt 0 ] || break
    SITE_HTTP_STATUS="$(curl -sS -L --max-time "$timeout" -o /dev/null -w '%{http_code}' http://localhost:8000 2>/dev/null || true)"
    if [ "$SITE_HTTP_STATUS" = "200" ]; then return 0; fi
    remaining=$((deadline - SECONDS))
    if [ "$remaining" -gt 0 ]; then
      if [ "$remaining" -gt 5 ]; then sleep 5; else sleep "$remaining"; fi
    fi
  done
  return 1
}

show_site_diagnostics() {
  echo "حالة الخدمة:"
  sudo systemctl is-active erpnext 2>&1 || true
  echo "آخر 20 سطر من سجل الخدمة:"
  sudo journalctl -u erpnext -n 20 --no-pager 2>&1 || true
  echo "أشهر 3 أسباب:"
  echo "1) Redis قديم شغال على 11000 أو 13000، وظهر Address already in use."
  echo "2) MariaDB عليه قفل أو فيه Lock wait timeout exceeded."
  echo "3) نقص ذاكرة أو فشل build أو تثبيت ناقص."
}

SITE_HTTP_STATUS="$(curl -sS -L --max-time 5 -o /dev/null -w '%{http_code}' http://localhost:8000 2>/dev/null || true)"
LOCK_WAIT_FOUND=0
if sudo journalctl -u erpnext --since "$SERVICE_START_TIME" --no-pager 2>/dev/null | grep -Fq "Lock wait timeout exceeded"; then
  LOCK_WAIT_FOUND=1
fi
RECOVERY_NEEDED=0
if [ "$LOCK_WAIT_FOUND" = "1" ] || { [ "$SITE_HTTP_STATUS" != "200" ] && [ "$SITE_HTTP_STATUS" != "000" ]; }; then
  RECOVERY_NEEDED=1
elif [ "$SITE_HTTP_STATUS" != "200" ]; then
  if wait_for_site_200; then
    SELF_CHECK_OK=1
  else
    RECOVERY_NEEDED=1
  fi
else
  SELF_CHECK_OK=1
fi
if [ "$RECOVERY_NEEDED" = "1" ]; then
  warn "الموقع رجّع HTTP $SITE_HTTP_STATUS أو ظهر Lock wait timeout؛ هعمل restart لـMariaDB وأمسح الكاش وأحاول تاني."
  if sudo systemctl restart mariadb; then
    ok "MariaDB اتعمله restart"
  else
    warn "تعذر عمل restart لـMariaDB."
  fi
  cd "$BENCH_DIR"
  if bench --site "$SITE" clear-cache; then
    ok "كاش الموقع اتمسح"
  else
    warn "تعذر مسح كاش الموقع."
  fi
  if wait_for_site_200; then
    SELF_CHECK_OK=1
  else
    SELF_CHECK_OK=0
  fi
fi

if ! sudo systemctl is-active --quiet erpnext; then
  SELF_CHECK_OK=0
  warn "الخدمة مش active بعد فحص الموقع. السبب المحتمل: Redis قديم أو خطأ في MariaDB؛ راجع التشخيص."
fi
if [ "$SELF_CHECK_OK" != "1" ]; then
  show_site_diagnostics
  exit 1
fi
ok "الفحص الذاتي نجح: الخدمة active والموقع بيرجع HTTP 200."

# ------------------------------------------------------- 14) النسخ الاحتياطي
STAGE="14/$TOTAL  إعداد النسخ الاحتياطي واختباره"
say "14/$TOTAL  النسخ الاحتياطي إلى Google Drive"
BACKUP_SETUP="$SRC/$REPO_NAME-main/customizations/setup-backup.sh"
if [ -f "$BACKUP_SETUP" ]; then
  bash "$BACKUP_SETUP" "$SITE" "$BENCH_DIR" || warn "إعداد Google Drive ما اكتملش؛ ERPNext المحلي لسه متثبت."
else
  warn "ملف إعداد النسخ الاحتياطي مش موجود: $BACKUP_SETUP"
fi

# ------------------------------------------------------- 15) الوصول من بره ثم الملخص
STAGE="15/$TOTAL  الوصول من بره (Tailscale Funnel)"
say "15/$TOTAL  الوصول من بره"
configure_tailscale_funnel

STAGE="15/$TOTAL  الملخص"
say "15/$TOTAL  خلص التثبيت"

echo
echo "  التطبيقات المركّبة:"
bench --site "$SITE" list-apps || true
echo
echo "  فحص easyorders_bridge:"
bench --site "$SITE" execute easyorders_bridge.api.check_install || warn "الفحص مرجّعش بيانات، شوف README المحطة 11"

echo
echo "  فحص التكويد التلقائي:"
check_auto_item_code
echo
echo "════════════════════════════════════════════════════════"
echo "  لينك النظام:            http://localhost:8000"
echo "  المستخدم:               Administrator"
echo "  الباسورد:               $ADMINPASS"
echo "  باسورد MariaDB:         $DBPASS"
echo "  (الاتنين محفوظين في:     $PW_FILE)"
echo "  حالة الخدمة:            $(systemctl is-active erpnext 2>/dev/null || echo غير معروفة)"
echo "  بناء الواجهة:           $BUILD_OK"
echo "  النسخ الاحتياطي:        $(backup_summary)"
if [ -n "$FUNNEL_URL" ]; then
  if [ "$FUNNEL_TARGET_OK" = "1" ]; then
    echo "  Tailscale Funnel:       $FUNNEL_URL"
    if [ "$FUNNEL_DNS_RESOLVED" = "0" ]; then
      echo "  ملاحظة:                 DNS لسه ما اتحلش؛ استنى شوية قبل التجربة."
    fi
  else
    echo "  Funnel حالي (لم أغيره): $FUNNEL_URL"
    echo "  ملاحظة:                 إعداد Funnel الحالي مش متأكد إنه بيوصل لـERPNext."
  fi
else
  echo "  Tailscale Funnel:       مش متاح؛ راجع التحذير اللي ظهر فوق."
fi
echo "════════════════════════════════════════════════════════"
echo
echo "  أول مرة بس: اقفل الجهاز وافتحه، واستنى دقيقتين، وبعدها افتح"
echo "  http://localhost:8000 من متصفح ويندوز."
echo
echo "  عايز تفتحه من موبايلك وإنت بره البيت؟ شوف README، المحطة 14."
echo "  عايز تعرف إزاي تشغّل/توقف/تشوف اللوج؟ شوف README، آخر قسم."
echo

exit 0
