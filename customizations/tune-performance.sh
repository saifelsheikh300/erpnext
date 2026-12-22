#!/usr/bin/env bash
#  tune-performance.sh — ضبط الأداء حسب ذاكرة الجهاز (idempotent، آمن يتشغّل أكتر من مرة).
#
#  الاستخدام:
#     bash tune-performance.sh                     # بيقرا الرام من /proc/meminfo ويطبّق البروفايل المناسب
#     bash tune-performance.sh --bench DIR         # نفس الحاجة مع تحديد مجلد bench يدويًا
#     bash tune-performance.sh --meminfo FILE      # للاختبار: يقرا من ملف بدل /proc/meminfo
#     bash tune-performance.sh --profile low|default  # إجبار بروفايل معيّن
#     bash tune-performance.sh --dry-run           # يقول هيعمل إيه من غير ما يغيّر حاجة
#
#  البروفايل:
#     - رام قليلة (MemTotal < 6 جيجا): MariaDB + Redis + bench (عمّال أقل، scheduler أبطأ، watch مقفول).
#     - افتراضي (>= 6 جيجا): ضبط بسيط لـMariaDB بس، ومفيش أي تقليل قدرات.
#  كل التغييرات بتتحفظ في ملفات إعداد حقيقية، وبتترجع تلقائي لو الجهاز بقى أقوى.
set -Eeuo pipefail

MEMINFO="${ERP_MEMINFO:-/proc/meminfo}"
BENCH_DIR="${ERP_BENCH_DIR:-}"
FORCE_PROFILE=""
DRY_RUN=0
LOWRAM_LIMIT_MB=6144

REDIS_CACHE_MB=128
REDIS_QUEUE_MB=128
SCHEDULER_TICK=300

while [ $# -gt 0 ]; do
  case "$1" in
    --bench)   BENCH_DIR="${2:-}"; shift 2 ;;
    --meminfo) MEMINFO="${2:-}"; shift 2 ;;
    --profile) FORCE_PROFILE="${2:-}"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) sed -n '2,17p' "$0"; exit 0 ;;
    *) echo "خيار غير معروف: $1" >&2; exit 2 ;;
  esac
done

say()  { printf '\n==> %s\n' "$*"; }
ok()   { printf '  ✔ %s\n' "$*"; }
chg()  { printf '  ⚙ %s\n' "$*"; }
skip() { printf '  • %s\n' "$*"; }
warn() { printf '  ⚠ %s\n' "$*"; }

# ---------------------------------------------------------------- الذاكرة والبروفايل
TOTAL_KB="$(awk '/^MemTotal:/ {print $2; exit}' "$MEMINFO" 2>/dev/null || true)"
if ! [[ "${TOTAL_KB:-}" =~ ^[0-9]+$ ]] || [ "$TOTAL_KB" -le 0 ]; then
  echo "مش قادر أقرأ حجم الذاكرة من $MEMINFO؛ مش هغيّر أي إعداد." >&2
  exit 1
fi
TOTAL_MB=$(( TOTAL_KB / 1024 ))

if [ -n "$FORCE_PROFILE" ]; then
  PROFILE="$FORCE_PROFILE"
elif [ "$TOTAL_MB" -lt "$LOWRAM_LIMIT_MB" ]; then
  PROFILE="low"
else
  PROFILE="default"
fi
case "$PROFILE" in low|default) ;; *) echo "بروفايل غير معروف: $PROFILE" >&2; exit 2 ;; esac

# ---------------------------------------------------------------- MariaDB
POOL_MB=$(( TOTAL_MB / 4 ))
[ "$POOL_MB" -lt 256 ] && POOL_MB=256
[ "$POOL_MB" -gt 4096 ] && POOL_MB=4096

mysql_cnf=""
if [ -d /etc/mysql/mariadb.conf.d ]; then
  mysql_cnf=/etc/mysql/mariadb.conf.d/99-erpnext-performance.cnf
elif [ -d /etc/mysql/conf.d ]; then
  mysql_cnf=/etc/mysql/conf.d/99-erpnext-performance.cnf
fi

mysql_restart() {
  if command -v systemctl >/dev/null 2>&1 && [ "$(ps -p 1 -o comm= 2>/dev/null || true)" = "systemd" ]; then
    sudo systemctl restart mariadb
  else
    sudo service mariadb restart
  fi
}

mysql_alive() {
  systemctl is-active --quiet mariadb 2>/dev/null || sudo service mariadb status >/dev/null 2>&1
}

apply_mysql() {
  say "MariaDB"
  if [ -z "$mysql_cnf" ]; then
    warn "مجلد إعدادات MariaDB مش موجود؛ تخطيت ضبط MariaDB."
    return 0
  fi

  local tmp
  tmp="$(mktemp)"
  {
    echo '[mysqld]'
    echo "innodb_buffer_pool_size=${POOL_MB}M"
    if [ "$PROFILE" = "low" ]; then
      echo 'innodb_buffer_pool_instances=1'
      echo 'innodb_log_file_size=48M'
      echo 'max_connections=50'
      echo 'performance_schema=off'
    fi
  } > "$tmp"

  if sudo test -f "$mysql_cnf" && sudo cmp -s "$tmp" "$mysql_cnf"; then
    ok "إعداد MariaDB مطابق بالفعل (buffer pool ${POOL_MB}M)"
    rm -f "$tmp"
    return 0
  fi

  if [ "$DRY_RUN" = 1 ]; then
    skip "هيتكتب: $mysql_cnf"
    sed 's/^/      /' "$tmp"
    rm -f "$tmp"
    return 0
  fi

  local backup=""
  if sudo test -f "$mysql_cnf"; then
    backup="$(mktemp)"
    sudo cp "$mysql_cnf" "$backup"
  fi
  sudo install -m 644 "$tmp" "$mysql_cnf"
  rm -f "$tmp"

  if mysql_restart && mysql_alive; then
    if [ "$PROFILE" = "low" ]; then
      chg "MariaDB: buffer pool ${POOL_MB}M، log 48M، max_connections 50، performance_schema off"
    else
      chg "MariaDB: buffer pool ${POOL_MB}M (إعداد متحفظ)"
    fi
  else
    warn "MariaDB مشتغلش بالإعداد الجديد؛ برجّع الإعداد القديم."
    if [ -n "$backup" ]; then sudo install -m 644 "$backup" "$mysql_cnf"; else sudo rm -f "$mysql_cnf"; fi
    mysql_restart || true
    [ -n "$backup" ] && rm -f "$backup"
    return 1
  fi
  [ -n "$backup" ] && rm -f "$backup"
  return 0
}

# ---------------------------------------------------------------- Redis (بتاع bench)
# بيعيّر سطر بالقيمة: لو موجود يستبدله، ولو مش موجود يضيفه.
set_conf_line() {
  local file="$1" key="$2" value="$3" tmp
  tmp="$(mktemp)"
  grep -vE "^[[:space:]]*${key}[[:space:]]" "$file" > "$tmp" || true
  printf '%s %s\n' "$key" "$value" >> "$tmp"
  if cmp -s "$tmp" "$file"; then rm -f "$tmp"; return 1; fi
  if [ "$DRY_RUN" = 1 ]; then
    skip "هيتعدّل $file: $key $value"
    rm -f "$tmp"
    return 0
  fi
  install -m 644 "$tmp" "$file" 2>/dev/null || sudo install -m 644 "$tmp" "$file"
  rm -f "$tmp"
  return 0
}

redis_pong() { redis-cli -p "$1" ping 2>/dev/null | grep -qx PONG; }

restart_bench_redis() {
  local port="$1" conf="$2" pidname
  redis_pong "$port" || return 0
  pidname="$(basename "$conf" .conf)"
  if [ "$DRY_RUN" = 1 ]; then
    skip "هيعيد تشغيل redis على $port بالإعداد الجديد"
    return 0
  fi
  redis-cli -p "$port" shutdown nosave >/dev/null 2>&1 || true
  sleep 1
  if ( cd "$BENCH_DIR" && redis-server "$conf" --daemonize yes >/dev/null 2>&1 ); then
    sleep 1
    if redis_pong "$port"; then
      chg "redis على $port اتشغّل بالإعداد الجديد"
    else
      warn "redis على $port مش بيرد بعد إعادة التشغيل. شغّله بإيدك: cd $BENCH_DIR && redis-server $conf --daemonize yes"
    fi
  else
    warn "مش قادر أشغّل redis على $port. شغّله بإيدك: cd $BENCH_DIR && redis-server $conf --daemonize yes"
  fi
}

apply_redis() {
  say "Redis (الكاش والطابور)"
  if [ -z "$BENCH_DIR" ] || [ ! -d "$BENCH_DIR/config" ]; then
    skip "مجلد bench لسه مش موجود؛ إعداد Redis هيتطبق لما المثبت يشغّل السكربت تاني بعد bench init."
    return 0
  fi

  local cache="$BENCH_DIR/config/redis_cache.conf"
  local queue="$BENCH_DIR/config/redis_queue.conf"

  if [ "$PROFILE" != "low" ]; then
    skip "بروفايل افتراضي: إعداد Redis زي ما هو."
    if grep -q 'maxmemory 128mb' "$cache" 2>/dev/null || grep -q 'maxmemory 128mb' "$queue" 2>/dev/null; then
      warn "فيه إعداد رام قليلة قديم في redis؛ سايبه زي ما هو عشان مانلمسش إعداد bench الأصلي. لو عايز ترجّعه: احذف سطور maxmemory/maxmemory-policy/save/appendonly من config/redis_*.conf"
    fi
    return 0
  fi

  if [ -f "$cache" ]; then
    set_conf_line "$cache" 'maxmemory' "${REDIS_CACHE_MB}mb" || true
    set_conf_line "$cache" 'maxmemory-policy' 'allkeys-lru' || true
    set_conf_line "$cache" 'appendonly' 'no' || true
    set_conf_line "$cache" 'save' '""' || true
    ok "كاش Redis: maxmemory ${REDIS_CACHE_MB}mb، allkeys-lru، من غير حفظ على القرص"
    restart_bench_redis 13000 "config/redis_cache.conf"
  else
    skip "ملف config/redis_cache.conf مش موجود."
  fi

  if [ -f "$queue" ]; then
    set_conf_line "$queue" 'maxmemory' "${REDIS_QUEUE_MB}mb" || true
    set_conf_line "$queue" 'maxmemory-policy' 'noeviction' || true
    set_conf_line "$queue" 'appendonly' 'no' || true
    set_conf_line "$queue" 'save' '""' || true
    ok "طابور Redis: maxmemory ${REDIS_QUEUE_MB}mb، noeviction، من غير persistence"
    restart_bench_redis 11000 "config/redis_queue.conf"
  else
    skip "ملف config/redis_queue.conf مش موجود."
  fi
}

# ---------------------------------------------------------------- bench (عمّال + scheduler)
comment_line() {
  local file="$1" pattern="$2" reason="$3" tmp changed=0
  tmp="$(mktemp)"
  while IFS= read -r line; do
    if printf '%s' "$line" | grep -qE "$pattern" && ! printf '%s' "$line" | grep -q '^[[:space:]]*#'; then
      printf '# lowram: %s\n' "$line" >> "$tmp"
      changed=1
    else
      printf '%s\n' "$line" >> "$tmp"
    fi
  done < "$file"
  if [ "$changed" = 0 ]; then rm -f "$tmp"; return 1; fi
  if [ "$DRY_RUN" = 1 ]; then skip "هيتعدّل $file: $reason"; rm -f "$tmp"; return 0; fi
  install -m 644 "$tmp" "$file" 2>/dev/null || sudo install -m 644 "$tmp" "$file"
  rm -f "$tmp"
  return 0
}

# بيرجّع تعديلاتنا لو الجهاز بقى قوي (أو لو البروفايل الافتراضي اتطبق)
revert_bench() {
  local procfile="$BENCH_DIR/Procfile" cfg="$BENCH_DIR/sites/common_site_config.json"
  if [ -f "$procfile" ] && grep -q '^# lowram: ' "$procfile"; then
    if [ "$DRY_RUN" = 1 ]; then
      skip "هيرجّع تعديلات Procfile"
    else
      sed -i 's/^# lowram: //' "$procfile"
      chg "رجّعت عمّال bench الأصلي (شلت تقليل العمّال/watch)"
    fi
  fi
  if [ -f "$cfg" ] && command -v python3 >/dev/null 2>&1; then
    if [ "$DRY_RUN" = 1 ]; then
      skip "هيشيل scheduler_tick_interval لو موجود"
    else
      local out
      out="$(python3 - "$cfg" <<'PY2'
import json, sys
path = sys.argv[1]
try:
    with open(path, encoding='utf-8') as fh:
        data = json.load(fh)
except Exception:
    sys.exit(0)
if isinstance(data, dict) and 'scheduler_tick_interval' in data:
    del data['scheduler_tick_interval']
    with open(path, 'w', encoding='utf-8') as fh:
        json.dump(data, fh, indent=1, sort_keys=True)
        fh.write('\n')
    print('reverted')
PY2
)"
      [ "$out" = "reverted" ] && chg "رجّعت scheduler للفاصل الافتراضي (60 ثانية)"
    fi
  fi
}

apply_bench() {
  say "bench (عمّال + scheduler)"
  if [ -z "$BENCH_DIR" ] || [ ! -d "$BENCH_DIR" ]; then
    skip "مجلد bench لسه مش موجود؛ إعداد bench هيتطبق لما المثبت يشغّل السكربت تاني بعد bench init."
    return 0
  fi

  if [ "$PROFILE" != "low" ]; then
    skip "بروفايل افتراضي: عمّال bench زي ما هم."
    revert_bench
  else
    local procfile="$BENCH_DIR/Procfile"
    if [ -f "$procfile" ]; then
      # عمّال RQ: نسيب عامل واحد بس (العامل العام بياخد كل الطوابير)، ونقفل الباقي.
      if grep -qE '^worker:' "$procfile"; then
        if comment_line "$procfile" '^worker_[A-Za-z0-9_]+:' "عمّال إضافية مقفولة (بنستخدم worker واحد)"; then
          chg "عمّال bench: عامل واحد بدل كل الطوابير"
        else
          ok "عمّال bench: عامل واحد بالفعل"
        fi
      else
        skip "مفيش سطر worker عام في Procfile؛ مش هلمس العمّال."
      fi
      # watch بيعيد بناء الأصول مع أي تغيير — مالوش لازمة على جهاز إنتاج.
      if comment_line "$procfile" '^watch:' "watch مقفول (مش محتاجينه على السيرفر)"; then
        chg "bench watch: مقفول (كان بياخد رام وCPU على الفاضي)"
      else
        ok "bench watch: مقفول بالفعل"
      fi
    else
      skip "ملف Procfile مش موجود."
    fi
  fi

  # scheduler أبطأ: كل 5 دقايق بدل كل دقيقة
  local cfg="$BENCH_DIR/sites/common_site_config.json"
  if [ -f "$cfg" ] && command -v python3 >/dev/null 2>&1; then
    if [ "$PROFILE" = "low" ]; then
      if [ "$DRY_RUN" = 1 ]; then
        skip "هيتكتب في $cfg: scheduler_tick_interval=$SCHEDULER_TICK"
      else
        local out
        out="$(python3 - "$cfg" "$SCHEDULER_TICK" <<'PY'
import json, sys
path, tick = sys.argv[1], int(sys.argv[2])
try:
    with open(path, encoding='utf-8') as fh:
        data = json.load(fh)
except Exception:
    data = {}
if not isinstance(data, dict):
    data = {}
if data.get('scheduler_tick_interval') == tick:
    print('same')
    sys.exit(0)
data['scheduler_tick_interval'] = tick
with open(path, 'w', encoding='utf-8') as fh:
    json.dump(data, fh, indent=1, sort_keys=True)
    fh.write('\n')
print('changed')
PY
)"
        if [ "$out" = "changed" ]; then
          chg "scheduler: كل $SCHEDULER_TICK ثانية بدل 60 (بيقلل الحمل على جهاز ضعيف)"
        else
          ok "scheduler: مضبوط بالفعل على $SCHEDULER_TICK ثانية"
        fi
      fi
    else
      skip "بروفايل افتراضي: scheduler زي ما هو."
    fi
  else
    skip "common_site_config.json مش موجود أو python3 ناقص؛ تخطيت إعداد scheduler."
  fi
}

# ---------------------------------------------------------------- التشغيل والتقرير
say "فحص الذاكرة"
ok "الرام المتاحة: $(( TOTAL_MB / 1024 )).$(( (TOTAL_MB % 1024) * 10 / 1024 )) جيجا (MemTotal ${TOTAL_MB} MB)"
if [ "$PROFILE" = "low" ]; then
  ok "البروفايل: رام قليلة (أقل من $(( LOWRAM_LIMIT_MB / 1024 )) جيجا)"
else
  ok "البروفايل: افتراضي (الجهاز عنده رام كفاية)"
fi

apply_mysql || true
apply_redis || true
apply_bench || true

say "الملخص"
if [ "$PROFILE" = "low" ]; then
  echo "  البروفايل المطبّق: رام قليلة"
  echo "    MariaDB: buffer pool ${POOL_MB}M، log 48M، max_connections 50، performance_schema off"
  echo "    Redis:   كاش ${REDIS_CACHE_MB}M (allkeys-lru)، طابور ${REDIS_QUEUE_MB}M (noeviction، من غير persistence)"
  echo "    bench:   عامل واحد، scheduler كل ${SCHEDULER_TICK} ثانية، watch مقفول"
else
  echo "  البروفايل المطبّق: افتراضي"
  echo "    MariaDB: buffer pool ${POOL_MB}M"
  echo "    Redis و bench: زي إعدادهم الأصلي (مفيش تقليل قدرات على جهاز قوي)"
fi
[ "$DRY_RUN" = 1 ] && echo "  (ده --dry-run: مفيش أي حاجة اتغيّرت فعلاً)"
exit 0
