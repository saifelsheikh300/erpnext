#!/usr/bin/env bash
# fix-services.sh — يصلّح خدمات ERPNext على جهاز متثبت بالنسخة القديمة.
#
# الاستخدام (من غير تحميل ولا قراءة من الترمينال):
#   curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext-15/main/fix-services.sh | bash
#
# بيعمل إيه:
#   - بيكتب الوحدات الأربعة: erpnext-redis (redis 11000 و13000) → erpnext (bench serve) → erpnext-worker وerpnext-scheduler.
#   - bench serve --port 8000 من غير --host (النسخ الجديدة من bench مفيهاش الخيار ده وبتسمع على 0.0.0.0 لوحدها).
#   - redis في وحدة مستقلة Type=forking، فمش بيموت لما erpnext تعيد التشغيل.
#   - daemon-reload ثم enable --now بالترتيب، وبعدها بيطبع حالة كل وحدة.
#
# مش بيعيد تثبيت أي حاجة، ومش بيلمس الداتابيز ولا الموقع ولا التخصيصات.
# آمن لو اتشغل أكتر من مرة: بيكتب نفس الملفات ونفس المحتوى كل مرة.

set -uo pipefail

ok()   { printf '\033[32m[OK]\033[0m %s\n' "$*"; }
warn() { printf '\033[33m[!]\033[0m %s\n' "$*"; }
die()  { printf '\033[31m[✖]\033[0m %s\n' "$*" >&2; exit 1; }

# ------------------------------------------------------------------ المستخدم
if [ "$(id -u)" -eq 0 ]; then
  if [ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != "root" ]; then
    RUN_USER="$SUDO_USER"
    SUDO=""
  else
    die "شغّل السكربت من حساب المستخدم العادي (اللي عليه bench)، مش من root."
  fi
else
  RUN_USER="$(id -un)"
  SUDO="sudo"
fi
RUN_HOME="$(getent passwd "$RUN_USER" | cut -d: -f6)"
[ -n "${RUN_HOME:-}" ] || RUN_HOME="$HOME"

# ------------------------------------------------------------------ bench dir
BENCH_DIR="$RUN_HOME/frappe/frappe-bench"
if [ ! -d "$BENCH_DIR/apps" ]; then
  for _cand in /frappe/frappe-bench /home/*/frappe/frappe-bench "$RUN_HOME/frappe-bench"; do
    if [ -d "$_cand/apps" ] && [ -d "$_cand/sites" ]; then
      BENCH_DIR="$_cand"
      break
    fi
  done
  unset _cand
fi
if [ ! -d "$BENCH_DIR/apps" ] || [ ! -d "$BENCH_DIR/sites" ]; then
  die "مش لاقي مجلد bench. دوّرت في: $RUN_HOME/frappe/frappe-bench و /frappe/frappe-bench و /home/*/frappe/frappe-bench. لو الـbench في مكان تاني قولّي المسار."
fi

# ------------------------------------------------------------------ PATH
BENCH_BIN="$RUN_HOME/.local/bin"
NODE_BIN=""
if command -v node >/dev/null 2>&1; then
  NODE_BIN="$(dirname "$(command -v node)")"
fi
BENCH_PATH="$NODE_BIN:$BENCH_BIN:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
BENCH_PATH="${BENCH_PATH#:}"

UNIT_FILE="/etc/systemd/system/erpnext.service"
WORKER_UNIT="/etc/systemd/system/erpnext-worker.service"
SCHED_UNIT="/etc/systemd/system/erpnext-scheduler.service"
REDIS_UNIT="/etc/systemd/system/erpnext-redis.service"

printf '\n== إصلاح خدمات ERPNext ==\n'
printf 'المستخدم: %s\n' "$RUN_USER"
printf 'مجلد bench: %s\n\n' "$BENCH_DIR"

# أي Drop-In قديم (override.conf) بيغلب ملف الوحدة الأصلي، فأي تصليح يدوي قديم هيفضل
# بيفرض الأمر الغلط (زي bench serve --host). بنمسحه قبل ما نكتب الوحدات.
for _dropin in erpnext.service.d erpnext-worker.service.d erpnext-scheduler.service.d erpnext-redis.service.d; do
  if [ -d "/etc/systemd/system/$_dropin" ]; then
    $SUDO rm -rf "/etc/systemd/system/$_dropin"
    warn "اتمسح Drop-In قديم: /etc/systemd/system/$_dropin"
  fi
done
unset _dropin
ok "مفيش أي Drop-In قديم بيعطّل الوحدات"

# redis في وحدة مستقلة: systemd بيموت أي عملية اتولدت جوه cgroup الوحدة لما تعيد تشغيلها،
# فتشغيل redis من ExecStartPre كان بيخليه يموت بعد أول restart.
write_redis_unit() {
  $SUDO tee "$REDIS_UNIT" >/dev/null <<REDIS_UNIT_END
[Unit]
Description=ERPNext redis (queue 11000 + cache 13000)
After=network.target

[Service]
Type=forking
RemainAfterExit=yes
User=$RUN_USER
Environment=HOME=$RUN_HOME
Environment=PATH=$BENCH_PATH
WorkingDirectory=$BENCH_DIR
ExecStart=/bin/bash -lc "redis-cli -p 11000 ping >/dev/null 2>&1 || redis-server config/redis_queue.conf --daemonize yes; redis-cli -p 13000 ping >/dev/null 2>&1 || redis-server config/redis_cache.conf --daemonize yes"
ExecStop=/bin/bash -lc "redis-cli -p 11000 shutdown nosave || true; redis-cli -p 13000 shutdown nosave || true"

[Install]
WantedBy=multi-user.target
REDIS_UNIT_END
}

write_unit() { # $1=file $2=description $3=extra After= $4=extra Wants= $5=command $6=RestartSec
  $SUDO tee "$1" >/dev/null <<UNIT_END
[Unit]
Description=$2
After=network.target mariadb.service $3
Wants=$4

[Service]
Type=simple
User=$RUN_USER
Environment=HOME=$RUN_HOME
Environment=PATH=$BENCH_PATH
WorkingDirectory=$BENCH_DIR
ExecStart=/bin/bash -lc "exec $5"
Restart=always
RestartSec=$6

[Install]
WantedBy=multi-user.target
UNIT_END
}

write_redis_unit
ok "وحدة redis اتكتبت (11000 و13000)"
write_unit "$UNIT_FILE"  "ERPNext web (bench serve)"           "erpnext-redis.service"                    "erpnext-redis.service"                    "bench serve --port 8000"               5
write_unit "$WORKER_UNIT" "ERPNext worker (bench worker)"      "erpnext.service erpnext-redis.service"    "erpnext.service erpnext-redis.service"    "bench worker --queue short,default,long" 10
write_unit "$SCHED_UNIT"  "ERPNext scheduler (bench schedule)" "erpnext.service erpnext-redis.service"    "erpnext.service erpnext-redis.service"    "bench schedule"                         10
ok "الوحدات التلاتة اتكتبت: erpnext + erpnext-worker + erpnext-scheduler"

$SUDO systemctl daemon-reload
$SUDO systemctl enable --now erpnext-redis >/dev/null 2>&1
sleep 2
$SUDO systemctl enable --now erpnext erpnext-worker erpnext-scheduler >/dev/null 2>&1
# لو الوحدة كانت شغالة بالفعل، enable --now مش بيعيد تشغيلها؛ بنعمل restart عشان تقرا الملف الجديد
$SUDO systemctl restart erpnext-redis erpnext erpnext-worker erpnext-scheduler
ok "الوحدات اتفعّلت واتعملها restart بالترتيب: redis ← الموقع ← worker/scheduler"

printf '\nمستني ٢٥ ثانية لحد ما يقوموا...\n'
sleep 25

# ------------------------------------------------------------------ الحالة
FAILED=""
for unit in erpnext-redis erpnext erpnext-worker erpnext-scheduler; do
  if $SUDO systemctl is-active --quiet "$unit"; then
    ok "$unit شغالة (active)"
  else
    warn "$unit مش شغالة"
    FAILED="$FAILED $unit"
  fi
done

# redis لازم يكون بيرد على 11000 و13000
for port in 11000 13000; do
  if redis-cli -p "$port" ping 2>/dev/null | grep -qx PONG; then
    ok "redis بيرد على $port"
  else
    warn "redis مش بيرد على $port"
    FAILED="$FAILED redis$port"
  fi
done

# المنفذ 8000 لازم يكون سامع
if command -v ss >/dev/null 2>&1; then
  if ss -ltn 2>/dev/null | grep -q ':8000 '; then
    ok "الموقع سامع على المنفذ 8000"
  else
    warn "مفيش حاجة سامعة على المنفذ 8000"
    FAILED="$FAILED port8000"
  fi
fi

if [ -n "$FAILED" ]; then
  printf '\n== آخر ٢٠ سطر لوج لكل وحدة مش شغالة ==\n'
  for unit in $FAILED; do
    case "$unit" in
      erpnext-redis|erpnext|erpnext-worker|erpnext-scheduler)
        printf '\n--- %s ---\n' "$unit"
        $SUDO journalctl -u "$unit" -n 20 --no-pager 2>/dev/null || warn "مفيش لوج لـ$unit"
        ;;
    esac
  done
  printf '\nفي حاجة مش شغالة. ابعت اللوج اللي فوق.\n'
  exit 1
fi

printf '\nخلص: الوحدات الأربعة شغالة والموقع بيرد على 8000. جرّب تفتح الموقع من المتصفح.\n'
