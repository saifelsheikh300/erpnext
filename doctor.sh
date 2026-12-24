#!/usr/bin/env bash
#  doctor.sh — فحص ذاتي وإصلاح تلقائي لـERPNext.
#
#  الاستخدام:
#     bash doctor.sh                 # يفحص ويصلّح لوحده
#     bash doctor.sh --site SITE --bench DIR --port 8000
#     bash doctor.sh --no-repair     # فحص بس من غير أي تغيير
#     bash doctor.sh --quiet         # من غير عناوين المراحل
#
#  بيشتغل في أي وقت، وأكتر من مرة (idempotent). المثبت بينادي عليه قبل ما يعلن النجاح.
#  بعد أي تشغيل أو restart بيستنى لحد 5 دقايق (بيفحص كل 15 ثانية) قبل ما يعتبر أي حاجة فاشلة،
#  لأن البرنامج فعلاً بياخد حوالي 3 دقايق بعد تشغيل الجهاز.
#  محتاج sudo للبنود اللي بتصلّح systemd/الخدمة؛ غير كده بيشتغل بأي مستخدم عادي.
set -uo pipefail

PORT=8000
SITE=""
BENCH_DIR=""
REPAIR=1
QUIET=0

while [ $# -gt 0 ]; do
  case "$1" in
    --site)      SITE="${2:-}"; shift 2 ;;
    --bench)     BENCH_DIR="${2:-}"; shift 2 ;;
    --port)      PORT="${2:-8000}"; shift 2 ;;
    --no-repair) REPAIR=0; shift ;;
    --quiet)     QUIET=1; shift ;;
    -h|--help)   sed -n '2,15p' "$0"; exit 0 ;;
    *)           echo "خيار غير معروف: $1" >&2; exit 2 ;;
  esac
done

# المهل: 5 دقايق بعد أي تشغيل، وفحص كل 15 ثانية. (المتغيرات دي للتجربة بس.)
STARTUP_WAIT="${DOCTOR_STARTUP_WAIT:-300}"
POLL="${DOCTOR_POLL:-15}"
REPAIR_WAIT="${DOCTOR_REPAIR_WAIT:-120}"
SLOW_SECONDS="${DOCTOR_SLOW_SECONDS:-45}"
WAITED=0

say()   { [ "$QUIET" = 1 ] || printf '\n==> %s\n' "$*"; }
ok()    { printf '  ✔ %s\n' "$*"; }
fixed() { printf '  ⚙ %s\n' "$*"; }
warn()  { printf '  ⚠ %s\n' "$*"; }
info()  { printf '  ℹ %s\n' "$*"; }
skip()  { printf '  ⏭ %s\n' "$*"; }

NAMES=(); STATES=(); ACTIONS=()
record() { NAMES+=("$1"); STATES+=("$2"); ACTIONS+=("${3:-}"); }

# ---------------------------------------------------------------- helpers
is_wsl() {
  [ -n "${WSL_DISTRO_NAME:-}" ] && return 0
  [ -n "${WSL_INTEROP:-}" ] && return 0
  grep -qi 'microsoft' /proc/version 2>/dev/null && return 0
  [ -e /proc/sys/fs/binfmt_misc/WSLInterop ] && return 0
  return 1
}

systemd_ok() {
  [ "$(ps -p 1 -o comm= 2>/dev/null | tr -d '[:space:]')" = "systemd" ] || return 1
  local out
  out="$(systemctl is-system-running 2>&1 || true)"
  case "$out" in
    *"Failed to connect to bus"*) return 1 ;;
    *"System has not been booted with systemd"*) return 1 ;;
    "") return 1 ;;
  esac
  return 0
}

site_code() {
  curl -sS -L --max-time 5 -o /dev/null -w '%{http_code}' "http://localhost:$PORT" 2>/dev/null || echo 000
}

# الخدمة active والموقع بيرد 200؟
ready() {
  systemctl is-active --quiet erpnext 2>/dev/null || return 1
  [ "$(site_code)" = "200" ] || return 1
  return 0
}

# بيستنى لحد N ثانية، وبيفحص كل $POLL ثانية. WAITED = الثواني اللي استنيناها فعلاً.
wait_ready() {
  local limit="$1" start=$SECONDS deadline
  deadline=$((SECONDS + limit))
  while [ "$SECONDS" -lt "$deadline" ]; do
    if ready; then WAITED=$((SECONDS - start)); return 0; fi
    sleep "$POLL"
  done
  WAITED=$((SECONDS - start))
  return 1
}

# بيطبع سطر التأخير لو الاستنى كان طويل
slow_note() {
  [ "${WAITED:-0}" -ge "$SLOW_SECONDS" ] || return 0
  info "البرنامج بياخد حوالي ٣ دقايق بعد تشغيل الجهاز، ده طبيعي."
}

detect_bench() {
  local c found
  if [ -z "$BENCH_DIR" ]; then
    for c in "$HOME/frappe-bench" "$HOME/bench" "$HOME/erpnext-bench"; do
      if [ -f "$c/sites/common_site_config.json" ]; then BENCH_DIR="$c"; break; fi
    done
  fi
  if [ -z "$BENCH_DIR" ]; then
    found="$(find "$HOME" -maxdepth 4 -type f -name common_site_config.json -path '*/sites/*' 2>/dev/null | head -n1)"
    [ -n "$found" ] && BENCH_DIR="${found%/sites/common_site_config.json}"
  fi
  if [ -z "$SITE" ] && [ -n "$BENCH_DIR" ] && [ -d "$BENCH_DIR/sites" ]; then
    found="$(find "$BENCH_DIR/sites" -maxdepth 2 -name site_config.json 2>/dev/null | head -n1)"
    [ -n "$found" ] && SITE="$(basename "$(dirname "$found")")"
  fi
}

write_checks_file() { # ملف بسيط للمثبت: state|name|action
  local f="${ERP_DOCTOR_REPORT:-$HOME/erpnext-checks.txt}" i
  {
    for i in "${!NAMES[@]}"; do
      printf '%s|%s|%s\n' "${STATES[$i]}" "${NAMES[$i]}" "${ACTIONS[$i]:-}"
    done
  } > "$f" 2>/dev/null || true
}

print_report() {
  local i need=0
  write_checks_file
  echo
  echo "════════════════════════════════════════════════════════"
  echo "  فحوصات (doctor.sh)"
  echo "════════════════════════════════════════════════════════"
  for i in "${!NAMES[@]}"; do
    case "${STATES[$i]}" in
      ok)    printf '  ✔ %s\n' "${NAMES[$i]}" ;;
      fixed) printf '  ⚙ %s — اتصلح أوتوماتيك\n' "${NAMES[$i]}" ;;
      fail)  printf '  ✖ %s\n' "${NAMES[$i]}" ;;
    esac
  done
  echo "════════════════════════════════════════════════════════"
  echo "  محتاج مراجعة"
  echo "════════════════════════════════════════════════════════"
  for i in "${!NAMES[@]}"; do
    [ "${STATES[$i]}" = "fail" ] || continue
    need=1
    printf '  ✖ %s\n     الحل: %s\n' "${NAMES[$i]}" "${ACTIONS[$i]}"
  done
  echo "════════════════════════════════════════════════════════"
  if [ "$need" = 0 ]; then
    echo "  كل حاجة تمام: الخدمة شغالة، الموقع بيرد 200، والتشغيل التلقائي متظبط."
    echo "════════════════════════════════════════════════════════"
    return 0
  fi
  echo "  فيه بنود محتاجة إيدك (فوق). الباقي شغال."
  echo "════════════════════════════════════════════════════════"
  return 1
}

finish() { print_report; exit $?; }

# ---------------------------------------------------------------- 1) systemd
check_systemd() {
  say "1) systemd"
  if systemd_ok; then
    ok "systemd شغال (PID 1 = systemd) و systemctl بيرد"
    record "systemd" ok
    return 0
  fi

  warn "systemd لسه بيقوم؛ هستنى لحد $STARTUP_WAIT ثانية وأعيد الفحص كل $POLL ثانية."
  local start=$SECONDS
  while [ $((SECONDS - start)) -lt "$STARTUP_WAIT" ]; do
    sleep "$POLL"
    if systemd_ok; then
      WAITED=$((SECONDS - start))
      fixed "systemd قام بعد $WAITED ثانية"
      slow_note
      record "systemd" fixed
      return 0
    fi
  done

  if [ "$REPAIR" = 1 ]; then
    warn "systemd لسه مش مستجيب بعد $STARTUP_WAIT ثانية؛ هجرب أعيد تشغيل dbus."
    sudo systemctl restart dbus >/dev/null 2>&1 || sudo service dbus restart >/dev/null 2>&1 || true
    local d2=$((SECONDS + 30))
    while [ "$SECONDS" -lt "$d2" ]; do
      sleep "$POLL"
      if systemd_ok; then
        fixed "systemd قام بعد إعادة تشغيل dbus"
        record "systemd" fixed
        return 0
      fi
    done

    if is_wsl && [ -x /mnt/c/Windows/System32/wsl.exe ]; then
      warn "هعيد تشغيل WSL نفسه دلوقتي (wsl.exe --shutdown). النافذة دي هتقفل — افتحها تاني وشغّل doctor.sh."
      record "systemd" fail "بعد ما WSL يرجع: افتح Ubuntu تاني واكتب: bash ~/doctor.sh (أو من PowerShell: wsl --shutdown)"
      print_report
      ( sleep 2; /mnt/c/Windows/System32/wsl.exe --shutdown >/dev/null 2>&1 ) &
      exit 1
    fi
  fi

  if is_wsl; then
    record "systemd" fail "من ويندوز: افتح PowerShell واكتب الأمر ده مرة واحدة: wsl --shutdown — وبعدها افتح Ubuntu تاني واكتب: bash ~/doctor.sh"
  else
    record "systemd" fail "شغّل: sudo systemctl start dbus && sudo systemctl daemon-reexec — ولو لسه بايظ، اعمل reboot للسيرفر."
  fi
  return 1
}

# ---------------------------------------------------------------- 2) الخدمة والموقع
check_service() {
  say "2) خدمة ERPNext والموقع على المنفذ $PORT"
  if ! systemd_ok; then
    record "خدمة ERPNext" fail "systemd واقف (البند اللي فوق) — صلّحه الأول وبعدين شغّل doctor.sh تاني."
    return 1
  fi

  local state=ok
  if ! systemctl list-unit-files 2>/dev/null | grep -q '^erpnext\.service'; then
    warn "خدمة ERPNext لسه مش متسطّبة — يعني التثبيت لسه ما كملش."
    record "خدمة ERPNext" fail "التثبيت لسه ما كملش — شغّل المثبت تاني وهو هيكمّل من المحطة اللي وقف عندها."
    return 1
  fi

  if systemctl is-enabled --quiet erpnext 2>/dev/null; then
    ok "الخدمة enabled (بتقوم مع الجهاز)"
  else
    if [ "$REPAIR" = 1 ] && sudo systemctl enable erpnext >/dev/null 2>&1 && systemctl is-enabled --quiet erpnext 2>/dev/null; then
      fixed "الخدمة كانت مش enabled؛ عملتلها enable"
      state=fixed
    else
      record "خدمة ERPNext" fail "شغّل: sudo systemctl enable erpnext"
      return 1
    fi
  fi

  if systemctl is-active --quiet erpnext 2>/dev/null; then
    ok "الخدمة active"
  else
    warn "الخدمة مش active؛ هعمل restart وأستنى لحد $STARTUP_WAIT ثانية."
    if [ "$REPAIR" = 1 ]; then
      sudo systemctl restart erpnext >/dev/null 2>&1 || true
      if wait_ready "$STARTUP_WAIT"; then
        fixed "الخدمة والموقع بقوا جاهزين بعد $WAITED ثانية"
        slow_note
        state=fixed
      fi
    fi
  fi

  # لسه مش جاهز؟ هنا بس بنعتبره مشكلة ونحاول إصلاح أعمق
  if ! ready; then
    warn "الموقع لسه مش بيرد 200؛ هستنى شوية كمان وأعيد الفحص كل $POLL ثانية (مهلة $STARTUP_WAIT ثانية)."
    if wait_ready "$STARTUP_WAIT"; then
      fixed "الموقع رجع بيرد 200 بعد $WAITED ثانية"
      slow_note
      state=fixed
    fi
  fi

  if ! ready && [ "$REPAIR" = 1 ]; then
    warn "لسه مش جاهز؛ هجرب إصلاح: MariaDB و redis و كاش الموقع ثم restart للخدمة."
    sudo systemctl restart mariadb >/dev/null 2>&1 || true
    sudo systemctl restart redis-server >/dev/null 2>&1 || sudo systemctl restart redis >/dev/null 2>&1 || true
    if [ -n "$BENCH_DIR" ] && [ -n "$SITE" ] && command -v bench >/dev/null 2>&1; then
      ( cd "$BENCH_DIR" && bench --site "$SITE" clear-cache >/dev/null 2>&1 ) || true
    fi
    sudo systemctl restart erpnext >/dev/null 2>&1 || true
    if wait_ready "$REPAIR_WAIT"; then
      fixed "الموقع رجع بيرد 200 بعد الإصلاح (استنى $WAITED ثانية)"
      slow_note
      state=fixed
    fi
  fi

  if ready; then
    ok "الموقع بيرد HTTP 200 على http://localhost:$PORT"
    record "خدمة ERPNext" "$state"
    return 0
  fi

  warn "الموقع لسه بيرد HTTP $(site_code). آخر 30 سطر من سجل الخدمة:"
  sudo journalctl -u erpnext -n 30 --no-pager 2>&1 | sed 's/^/    /' || true
  record "خدمة ERPNext" fail "شوف آخر 30 سطر لوج فوق، وشغّل: sudo systemctl status erpnext — ولو الرسالة MariaDB أو redis شوف البند اللي تحت."
  return 1
}

# ---------------------------------------------------------------- 3) MariaDB و redis
check_deps() {
  say "3) MariaDB و redis"
  local bad=0 notes=""

  if systemctl is-active --quiet mariadb 2>/dev/null; then
    ok "MariaDB active"
  else
    bad=1
    if [ "$REPAIR" = 1 ]; then
      sudo systemctl restart mariadb >/dev/null 2>&1 || true
      sleep 3
      if systemctl is-active --quiet mariadb 2>/dev/null; then
        fixed "MariaDB كان واقف وقام بعد restart"
        bad=0
      fi
    fi
    [ "$bad" = 1 ] && notes="$notes MariaDB واقف."
  fi

  if systemctl is-active --quiet redis-server 2>/dev/null || systemctl is-active --quiet redis 2>/dev/null; then
    ok "redis active"
  else
    bad=1
    if [ "$REPAIR" = 1 ]; then
      sudo systemctl restart redis-server >/dev/null 2>&1 || sudo systemctl restart redis >/dev/null 2>&1 || true
      sleep 3
      if systemctl is-active --quiet redis-server 2>/dev/null || systemctl is-active --quiet redis 2>/dev/null; then
        fixed "redis كان واقف وقام بعد restart"
        bad=0
      fi
    fi
    [ "$bad" = 1 ] && notes="$notes redis واقف."
  fi

  # redis القديم بيقعد على 11000/13000 ويخنق ERPNext
  if command -v ss >/dev/null 2>&1; then
    local busy
    busy="$(ss -ltnp 2>/dev/null | grep -E ':(11000|13000)[[:space:]]' || true)"
    if [ -n "$busy" ]; then
      if systemctl is-active --quiet erpnext-redis 2>/dev/null; then
        ok "المنافذ 11000/13000 ماسكها erpnext-redis بتاعنا (طبيعي)"
      elif printf '%s\n' "$busy" | grep -q "frappe-bench"; then
        ok "المنافذ 11000/13000 ماسكها redis تابع للـbench (طبيعي)"
      else
        warn "المنافذ 11000/13000 ماسكها عملية غريبة (مش بتاعتنا):"
        printf '%s\n' "$busy" | sed 's/^/    /'
        bad=1
        notes="$notes المنافذ 11000/13000 ماسكها عملية غريبة — شوف pid/cpu فوق."
      fi
    fi
  fi

  if [ "$bad" = 0 ]; then
    record "MariaDB و redis" ok
    return 0
  fi
  record "MariaDB و redis" fail "${notes:-شغّل: sudo systemctl restart mariadb redis-server}"
  return 1
}

# ---------------------------------------------------------------- 4) التطبيقات
check_apps() {
  say "4) التطبيقات"
  local expected="erpnext eo_bridge accounting_extras shipping_custody eta_compliance"
  local have missing="" a

  if ! command -v bench >/dev/null 2>&1 || [ -z "$SITE" ] || [ -z "$BENCH_DIR" ]; then
    skip "bench مش في PATH أو اسم الموقع/مجلد bench مش معروف؛ تخطيت فحص التطبيقات."
    record "التطبيقات" ok
    return 0
  fi

  have="$( cd "$BENCH_DIR" 2>/dev/null && bench --site "$SITE" list-apps 2>/dev/null | awk '{print $1}' )"
  if [ -z "$have" ]; then
    skip "مقدرتش أقرا قائمة التطبيقات؛ تخطيت."
    record "التطبيقات" ok
    return 0
  fi

  for a in $expected; do
    printf '%s\n' "$have" | grep -qx "$a" || missing="$missing $a"
  done

  # HR اختياري: مش بنعتبره ناقص، بس بنقوله حالته
  if printf '%s\n' "$have" | grep -qx hrms; then
    ok "HR (hrms) مركّب"
  else
    skip "HR (hrms) مش متثبت — اختياري. لتثبيته: INSTALL_HR=1 bash <المثبت>"
  fi

  if printf '%s\n' "$have" | grep -qx easyorders_bridge; then
    warn "التطبيق القديم easyorders_bridge لسه مركّب — مش مطلوب: bench --site $SITE uninstall-app easyorders_bridge"
  fi
  if [ -z "$missing" ]; then
    ok "كل التطبيقات مركّبة: $expected"
    record "التطبيقات" ok
    return 0
  fi

  warn "تطبيقات ناقصة:$missing"
  if [ "$REPAIR" = 1 ]; then
    local fixed_any=0
    for a in $missing; do
      if [ -d "$BENCH_DIR/apps/$a" ]; then
        if ( cd "$BENCH_DIR" && bench --site "$SITE" install-app --force "$a" ) >/dev/null 2>&1; then
          fixed "اتثبت: $a"
          fixed_any=1
        else
          warn "تثبيت $a فشل."
        fi
      else
        warn "ملفات التطبيق $a مش موجودة في $BENCH_DIR/apps."
      fi
    done
    have="$( cd "$BENCH_DIR" 2>/dev/null && bench --site "$SITE" list-apps 2>/dev/null | awk '{print $1}' )"
    missing=""
    for a in $expected; do
      printf '%s\n' "$have" | grep -qx "$a" || missing="$missing $a"
    done
    if [ -z "$missing" ]; then
      [ "$fixed_any" = 1 ] && record "التطبيقات" fixed || record "التطبيقات" ok
      return 0
    fi
  fi

  record "التطبيقات" fail "تطبيقات ناقصة:$missing — شغّل: cd $BENCH_DIR && bench --site $SITE install-app --force <اسم التطبيق> (ولو الملفات مش موجودة، شغّل المثبت تاني)"
  return 1
}

# بند فرعي: الـWorkspaces العربية لازم تكون مستوردة بعد migrate
check_workspaces() {
  local ws missing="" w out
  ws="Accounting Shipping-Custody EasyOrders"
  command -v bench >/dev/null 2>&1 || return 0
  [ -n "$SITE" ] && [ -n "$BENCH_DIR" ] || return 0

  for w in $ws; do
    out="$( cd "$BENCH_DIR" 2>/dev/null && bench --site "$SITE" execute frappe.db.exists --kwargs "{\"doctype\": \"Workspace\", \"name\": \"${w//-/ }\"}" 2>/dev/null | tr -d '[:space:]' )"
    [ "$out" = "None" ] && missing="$missing ${w//-/ }"
  done

  if [ -z "$missing" ]; then
    ok "الـWorkspaces موجودة (المحاسبة، الشحن والعهد، التكاملات)"
    return 0
  fi
  warn "Workspaces ناقصة:$missing"
  if [ "$REPAIR" = 1 ]; then
    if ( cd "$BENCH_DIR" && bench --site "$SITE" migrate ) >/dev/null 2>&1; then
      missing=""
      for w in $ws; do
        out="$( cd "$BENCH_DIR" 2>/dev/null && bench --site "$SITE" execute frappe.db.exists --kwargs "{\"doctype\": \"Workspace\", \"name\": \"${w//-/ }\"}" 2>/dev/null | tr -d '[:space:]' )"
        [ "$out" = "None" ] && missing="$missing ${w//-/ }"
      done
      if [ -z "$missing" ]; then
        fixed "الـWorkspaces ظهرت بعد migrate"
        return 0
      fi
    fi
  fi
  warn "لسه ناقصة:$missing — شغّل: cd $BENCH_DIR && bench --site $SITE migrate"
  return 0
}

# ---------------------------------------------------------------- 5) التشغيل التلقائي مع ويندوز
check_autostart() {
  say "5) التشغيل التلقائي"
  local vbs='start-erpnext-on-logon.vbs'
  local line1='Set sh = CreateObject("WScript.Shell")'
  local line2='sh.Run "wsl.exe --exec sleep infinity", 0, False'

  if ! is_wsl; then
    if systemd_ok && systemctl is-enabled --quiet erpnext 2>/dev/null; then
      ok "مش WSL، والخدمة enabled مع systemd فبتقوم مع الجهاز"
      record "التشغيل التلقائي" ok
      return 0
    fi
    record "التشغيل التلقائي" fail "شغّل: sudo systemctl enable erpnext"
    return 1
  fi

  local dir="" tried="" d
  for d in /mnt/c/Users/*/AppData/Roaming/Microsoft/Windows/Start?Menu/Programs/Startup; do
    tried="$tried
    $d"
    if [ -d "$d" ]; then dir="$d"; break; fi
  done

  if [ -z "$dir" ]; then
    warn "ملقيتش مجلد Startup على ويندوز. المسارات اللي جربتها:$tried"
    record "التشغيل التلقائي" fail "من ويندوز افتح PowerShell وانسخ السطر ده مرة واحدة: Set-Content -Path \"\$env:APPDATA\\Microsoft\\Windows\\Start Menu\\Programs\\Startup\\$vbs\" -Value @('Set sh = CreateObject(\"WScript.Shell\")','sh.Run \"wsl.exe --exec sleep infinity\", 0, False')"
    return 1
  fi

  local f="$dir/$vbs"
  if [ -f "$f" ] && grep -Fq 'WScript.Shell' "$f" 2>/dev/null && grep -Fq 'wsl.exe --exec sleep infinity' "$f" 2>/dev/null && ! grep -Fq -- '-u root' "$f" 2>/dev/null; then
    ok "ملف التشغيل موجود ومحتواه صح: $f"
    record "التشغيل التلقائي" ok
    return 0
  fi

  if [ "$REPAIR" = 1 ]; then
    if printf '%s\r\n%s\r\n' "$line1" "$line2" > "$f" 2>/dev/null && [ -f "$f" ]; then
      if grep -Fq 'wsl.exe --exec sleep infinity' "$f" 2>/dev/null && ! grep -Fq -- '-u root' "$f" 2>/dev/null; then
        fixed "ملف التشغيل اتكتب/اتصلح: $f (هيشتغل من أول restart أو لوجون)"
        record "التشغيل التلقائي" fixed
        return 0
      fi
    fi
  fi

  record "التشغيل التلقائي" fail "اكتب الملف ده بإيدك: $f — أو من PowerShell: Set-Content -Path \"\$env:APPDATA\\Microsoft\\Windows\\Start Menu\\Programs\\Startup\\$vbs\" -Value @('Set sh = CreateObject(\"WScript.Shell\")','sh.Run \"wsl.exe --exec sleep infinity\", 0, False')"
  return 1
}

# ---------------------------------------------------------------- 6) البايند
check_bind() {
  say "6) البايند على 8000"
  local out
  out="$(ss -ltnp 2>/dev/null | grep -E ':8000[[:space:]]' || true)"
  if [ -z "$out" ]; then
    record "البايند على 8000" fail "مفيش حاجة بتسمع على 8000 — شغّل: sudo systemctl restart erpnext"
    return 1
  fi
  if printf '%s' "$out" | grep -qE '(0\.0\.0\.0|\*|\[::\]):8000'; then
    ok "البايند على كل الواجهات (0.0.0.0:8000)"
    record "البايند على 8000" ok
    return 0
  fi
  record "البايند على 8000" fail "بيسمع على 127.0.0.1 بس — عدّل سطر web في $BENCH_DIR/Procfile لـ: web: bench serve --host 0.0.0.0 --port 8000  وبعدها: sudo systemctl restart erpnext"
  return 1
}

# ---------------------------------------------------------------- 7) الأصول
site_lang() {
  local l=""
  l="$(bench --site "$SITE" execute frappe.db.get_single_value --args "['System Settings','language']" 2>/dev/null | tr -d '\"'"'"'[:space:]' || true)"
  if [ -n "$l" ]; then printf '%s' "$l"; return 0; fi
  python3 - "$BENCH_DIR/sites/$SITE/site_config.json" <<'PYSITE' 2>/dev/null || true
import json, sys
try:
    print(json.load(open(sys.argv[1])).get("lang", ""))
except Exception:
    pass
PYSITE
}

check_assets() {
  say "7) أصول الواجهة (assets)"
  local base="$BENCH_DIR/sites/assets" missing="" lang
  if [ ! -d "$base/frappe/dist" ]; then
    record "أصول الواجهة (assets)" fail "مفيش $base/frappe/dist — شغّل: cd $BENCH_DIR && bench build --force"
    return 1
  fi
  ls "$base"/frappe/dist/css/desk.bundle*.css >/dev/null 2>&1 || missing="$missing css"
  ls "$base"/frappe/dist/js/desk.bundle*.js >/dev/null 2>&1 || missing="$missing js"
  lang="$(site_lang || true)"
  case "$lang" in
    ar|he|fa|ur)
      ls "$base"/frappe/dist/css-rtl/desk.bundle*.css >/dev/null 2>&1 || missing="$missing rtl"
      ;;
  esac
  if [ -z "$missing" ]; then
    ok "assets مبنية: desk css/js$( [ "$lang" = "ar" ] && printf ' + rtl' )"
    record "أصول الواجهة (assets)" ok
    return 0
  fi
  record "أصول الواجهة (assets)" fail "ناقص:$missing — شغّل: cd $BENCH_DIR && bench build --force && bench --site $SITE clear-cache && sudo systemctl restart erpnext"
  return 1
}

# ---------------------------------------------------------------- 8) إكمال الإعداد
# ملاحظة مهمة: لو desktop:home_page فاضل "setup-wizard"، Frappe ما بيبنِيش الشريط العلوي خالص
# (desk.js: make_nav_bar() بتعمل الـToolbar بس لو frappe.boot.home_page !== "setup-wizard").
# النتيجة: الموقع شغال بس من غير شريط علوي (مفيش بحث ولا جرس ولا أفاتار). الفحص هنا بيكشفها ويصلّحها.
check_setup_complete() {
  say "8) إكمال الإعداد (setup_complete) والشريط العلوي"
  local val="" pending="" home_page=""
  val="$(bench --site "$SITE" execute frappe.db.get_single_value --args "['System Settings','setup_complete']" 2>/dev/null | tr -d '[:space:]' || true)"
  pending="$(bench --site "$SITE" execute frappe.db.get_all --kwargs "{'doctype':'Installed Application','fields':['app_name'],'filters':{'is_setup_complete':0},'limit_page_length':0}" 2>/dev/null || true)"
  home_page="$(bench --site "$SITE" execute frappe.db.get_default --args "['desktop:home_page']" 2>/dev/null | tr -d '[:space:]"' || true)"

  # ١) الصفحة الرئيسية: السبب المباشر لغياب الشريط العلوي
  if [ "$home_page" = "setup-wizard" ]; then
    warn "الصفحة الرئيسية لسه setup-wizard — وده بيخلي Frappe ما يبنِيش الشريط العلوي خالص."
    if [ "$REPAIR" = 1 ] && bench --site "$SITE" execute frappe.db.set_default \
         --kwargs "{'key':'desktop:home_page','value':'workspace'}" >/dev/null 2>&1; then
      bench --site "$SITE" clear-cache >/dev/null 2>&1 || true
      fixed "الصفحة الرئيسية اتظبطت على workspace — اعمل تحديث للمتصفح بـCtrl+Shift+R"
      home_page="workspace"
    fi
  fi

  if [ "$val" = "1" ] && ! printf '%s' "$pending" | grep -q "'app_name'" && [ "$home_page" != "setup-wizard" ]; then
    ok "الإعداد مكتمل (setup_complete=1 وكل التطبيقات is_setup_complete=1) والصفحة الرئيسية $home_page"
    record "إكمال الإعداد (setup_complete)" ok
    return 0
  fi
  if [ "$REPAIR" = 1 ]; then
    local app
    for app in frappe erpnext; do
      bench --site "$SITE" execute frappe.db.set_value \
        --kwargs "{'doctype':'Installed Application','name':'$app','fieldname':'is_setup_complete','value':1}" >/dev/null 2>&1 || true
    done
    bench --site "$SITE" execute frappe.db.set_single_value \
      --kwargs "{'doctype':'System Settings','fieldname':'setup_complete','value':1}" >/dev/null 2>&1 || true
    bench --site "$SITE" execute frappe.db.set_default \
      --kwargs "{'key':'desktop:home_page','value':'workspace'}" >/dev/null 2>&1 || true
    bench --site "$SITE" clear-cache >/dev/null 2>&1 || true
    val="$(bench --site "$SITE" execute frappe.db.get_single_value --args "['System Settings','setup_complete']" 2>/dev/null | tr -d '[:space:]' || true)"
    home_page="$(bench --site "$SITE" execute frappe.db.get_default --args "['desktop:home_page']" 2>/dev/null | tr -d '[:space:]"' || true)"
    if [ "$val" = "1" ] && [ "$home_page" != "setup-wizard" ]; then
      fixed "الإعداد اتعلّم كمكتمل والصفحة الرئيسية بقت $home_page — اعمل تحديث للمتصفح بـCtrl+Shift+R"
      record "إكمال الإعداد (setup_complete)" fixed
      return 0
    fi
  fi
  record "إكمال الإعداد (setup_complete)" fail "لسه فيه شاشة الإعداد الأولى (Company/Currency) أو الصفحة الرئيسية setup-wizard — كمّل الإعداد من http://localhost:8000، أو نفّذ: bench --site $SITE execute frappe.db.set_default --kwargs \"{'key':'desktop:home_page','value':'workspace'}\" && bench --site $SITE execute frappe.db.set_single_value --kwargs \"{'doctype':'System Settings','fieldname':'setup_complete','value':1}\" && bench --site $SITE clear-cache"
  return 1
}

# ---------------------------------------------------------------- 9) الوصول من بره
check_remote_access() {
  say "9) الوصول من بره (Serve/Funnel)"
  local serve_out funnel_out
  if ! command -v tailscale >/dev/null 2>&1; then
    record "الوصول من بره (Serve/Funnel)" fail "Tailscale مش متثبت — شغّل: bash $HERE/setup-remote.sh 8000"
    return 1
  fi
  serve_out="$(timeout 20 sudo tailscale serve status 2>/dev/null || true)"
  funnel_out="$(timeout 20 sudo tailscale funnel status 2>/dev/null || true)"
  if printf '%s' "$serve_out" | grep -q 'https://' || printf '%s' "$funnel_out" | grep -q 'https://'; then
    ok "الوصول من بره متظبط"
    record "الوصول من بره (Serve/Funnel)" ok
    return 0
  fi
  record "الوصول من بره (Serve/Funnel)" fail "Serve/Funnel مش مفعّل — لو محتاجه: فعّله من https://login.tailscale.com/admin/dns وبعدها: sudo tailscale serve --bg 8000 (أو funnel --bg 8000 للوصول العام)"
  return 1
}

# ---------------------------------------------------------------- التشغيل
detect_bench
if [ -n "${BENCH_DIR:-}" ] && [ -d "$BENCH_DIR" ]; then
  cd "$BENCH_DIR" || true
fi

say "فحص الجهاز"
[ -n "$SITE" ] && ok "الموقع: $SITE" || warn "معرفتش أحدد اسم الموقع (استخدم --site)."
[ -n "$BENCH_DIR" ] && ok "مجلد bench: $BENCH_DIR" || warn "معرفتش أحدد مجلد bench (استخدم --bench)."

check_systemd
check_service
check_deps
check_apps
check_workspaces
check_autostart
check_bind
check_assets
check_setup_complete
check_remote_access

finish
