#!/usr/bin/env bash
# reset-erpnext.sh — يمسح كل حاجة المثبت عملها على الجهاز (خدمات، قواعد بيانات، bench، مصادر، إعداد WSL).
# آمن: بيطبع اللي هيتحذف الأول، وبيطلب تأكيد، وبيشتغل على مسارات محددة بس. idempotent.
set -uo pipefail

YES=0
FULL=0
for a in "$@"; do
  case "$a" in
    -y|--yes) YES=1 ;;
    --full) FULL=1 ;;
    -h|--help) echo "الاستخدام: bash reset-erpnext.sh [--yes] [--full]"; echo "  --yes   من غير سؤال التأكيد"; echo "  --full  كمان بيوقف ويعطّل mariadb و redis-server و nginx و supervisor وبيشيل حزم nginx و supervisor"; exit 0 ;;
  esac
done

H="${HOME:?HOME مش معروف — مش هعمل حاجة}"
BENCH_DIR="$H/frappe/frappe-bench"
SRC_DIR="$H/src"
PROFILE="$H/.profile"
MARK_BEGIN="# >>> erpnext autostart >>>"
MARK_END="# <<< erpnext autostart <<<"
UNITS="erpnext erpnext-socketio erpnext-redis erpnext-worker erpnext-scheduler"
WSLCONF=/etc/wsl.conf

say()  { printf '\n==> %s\n' "$*"; }
ok()   { printf '  \u2714 %s\n' "$*"; }
warn() { printf '  \u26a0 %s\n' "$*"; }
info() { printf '  \u2139 %s\n' "$*"; }

mysql_root() { # يمرّر أي args لـ mysql كـ root بأول طريقة تشتغل
  if sudo -n mysql -e 'SELECT 1' >/dev/null 2>&1; then sudo -n mysql "$@"; return $?; fi
  if mysql -uroot -e 'SELECT 1' >/dev/null 2>&1; then mysql -uroot "$@"; return $?; fi
  local p=""
  p="$(grep -m1 -iE 'db[ _-]?(root[ _-]?)?pass' "$H/erpnext-passwords.txt" 2>/dev/null | sed 's/.*[:=][[:space:]]*//' | tr -d '\r')"
  if [ -n "${p:-}" ] && mysql -uroot -p"$p" -e 'SELECT 1' >/dev/null 2>&1; then mysql -uroot -p"$p" "$@"; return $?; fi
  return 1
}

list_dbs() {
  mysql_root -N -B -e "SELECT schema_name FROM information_schema.schemata WHERE schema_name LIKE '\\_%' OR schema_name IN ('site1.local','site1_local','site1')" 2>/dev/null || true
}

# ---------------------------------------------------------------- الملخص
say "ده اللي هيتحذف"
found=0
for u in $UNITS; do
  if systemctl list-unit-files 2>/dev/null | grep -q "^$u\.service"; then echo "  - خدمة systemd: $u"; found=1; fi
done
for f in /etc/systemd/system/erpnext*.service; do
  [ -e "$f" ] && { echo "  - ملف وحدة: $f"; found=1; }
done
[ -d "$BENCH_DIR" ] && { echo "  - مجلد bench: $BENCH_DIR"; found=1; }
for d in "$SRC_DIR/frappe" "$SRC_DIR/erpnext" "$SRC_DIR/erpnext-main"; do
  [ -d "$d" ] && { echo "  - مصادر: $d"; found=1; }
done
[ -f "$H/doctor.sh" ] && { echo "  - الاختصار: $H/doctor.sh"; found=1; }
grep -qs "$MARK_BEGIN" "$PROFILE" 2>/dev/null && { echo "  - بلوك التشغيل التلقائي في $PROFILE"; found=1; }
if command -v mysql >/dev/null 2>&1; then
  DBS="$(list_dbs)"
  if [ -n "$DBS" ]; then echo "  - قواعد بيانات:"; printf '%s\n' "$DBS" | sed 's/^/      /'; found=1; fi
fi
if command -v redis-cli >/dev/null 2>&1; then
  for p in 11000 13000; do
    [ "$(redis-cli -p $p ping 2>/dev/null || true)" = "PONG" ] && { echo "  - redis على المنفذ $p (هيتوقف)"; found=1; }
  done
fi
[ -f /etc/nginx/sites-enabled/erpnext-flow ] && { echo "  - موقع nginx: /etc/nginx/sites-enabled/erpnext-flow (وخدمة nginx هتتوقف)"; found=1; }
for f in /etc/supervisor/conf.d/*frappe* /etc/supervisor/conf.d/*erpnext*; do [ -e "$f" ] && { echo "  - إعداد supervisor: $f"; found=1; }; done
[ -L "$H/.local/bin/bench" ] && { echo "  - اختصار bench: $H/.local/bin/bench"; found=1; }
if command -v crontab >/dev/null 2>&1 && crontab -l 2>/dev/null | grep -qs 'frappe-bench'; then echo "  - سطور cron بتشاور على frappe-bench"; found=1; fi
[ -f "$H/erpnext-passwords.txt" ] && { echo "  - ملف الباسوردات: $H/erpnext-passwords.txt"; found=1; }
if [ "$FULL" = 1 ]; then
  for s in mariadb nginx supervisor redis-server; do
    systemctl list-unit-files 2>/dev/null | grep -q "^$s\.service" && { echo "  - خدمة النظام: $s (توقف وتعطيل)"; found=1; }
  done
  echo "  - حزم: nginx supervisor mariadb-server redis-server (apt purge) وبيانات /var/lib/mysql"
fi
if [ "$found" = 0 ]; then info "مفيش حاجة نمسحها — الجهاز نضيف خلاص."; exit 0; fi

if [ "$YES" != 1 ]; then
  printf '\nمتأكد؟ اكتب yes للمتابعة: '
  ans=""; read -r ans || ans=""
  case "$ans" in yes|YES|Yes|y|Y) ;; *) echo "اتلغى — مفيش حاجة اتغيرت."; exit 0 ;; esac
fi

# ---------------------------------------------------------------- 1) الخدمات
say "1) خدمات systemd"
for u in $UNITS; do
  if systemctl list-unit-files 2>/dev/null | grep -q "^$u\.service"; then
    sudo -n systemctl stop "$u" >/dev/null 2>&1 || true
    sudo -n systemctl disable "$u" >/dev/null 2>&1 || true
    ok "اتوقفت واتعطّلت: $u"
  fi
done
for f in /etc/systemd/system/erpnext*.service; do
  [ -e "$f" ] || continue
  if sudo -n rm -f "$f" 2>/dev/null; then ok "اتشال: $f"; else warn "مقدرتش أشيل $f (محتاج sudo)"; fi
done
sudo -n systemctl daemon-reload >/dev/null 2>&1 || true
sudo -n systemctl reset-failed >/dev/null 2>&1 || true

# ---------------------------------------------------------------- 1-ب) nginx و supervisor و bench
say "1-ب) nginx و supervisor و اختصار bench و cron"
if [ -e /etc/nginx/sites-enabled/erpnext-flow ] || [ -e /etc/nginx/sites-available/erpnext-flow ]; then
  sudo -n rm -f /etc/nginx/sites-enabled/erpnext-flow /etc/nginx/sites-available/erpnext-flow 2>/dev/null && ok "اتشال موقع nginx بتاعنا" || warn "مقدرتش أشيل موقع nginx (محتاج sudo)"
fi
if command -v systemctl >/dev/null 2>&1 && systemctl list-unit-files 2>/dev/null | grep -q '^nginx\.service'; then
  sudo -n systemctl stop nginx >/dev/null 2>&1 || true
  sudo -n systemctl disable nginx >/dev/null 2>&1 || true
  ok "nginx اتوقف واتعطّل"
fi
for f in /etc/supervisor/conf.d/*frappe* /etc/supervisor/conf.d/*erpnext*; do
  [ -e "$f" ] || continue
  sudo -n rm -f "$f" 2>/dev/null && ok "اتشال: $f" || warn "مقدرتش أشيل $f"
done
if command -v systemctl >/dev/null 2>&1 && systemctl list-unit-files 2>/dev/null | grep -q '^supervisor\.service'; then
  sudo -n systemctl stop supervisor >/dev/null 2>&1 || true
  sudo -n systemctl disable supervisor >/dev/null 2>&1 || true
  ok "supervisor اتوقف واتعطّل"
fi
[ -L "$H/.local/bin/bench" ] && { rm -f "$H/.local/bin/bench" && ok "اتشال اختصار bench"; }
if command -v crontab >/dev/null 2>&1 && crontab -l 2>/dev/null | grep -qs 'frappe-bench'; then
  crontab -l 2>/dev/null | grep -v 'frappe-bench' | crontab - && ok "اتشالت سطور cron بتاعة frappe-bench"
fi
[ -f "$H/erpnext-passwords.txt" ] && { rm -f "$H/erpnext-passwords.txt" && ok "اتشال ملف الباسوردات"; }

if [ "$FULL" = 1 ]; then
  say "1-ج) خدمات النظام (--full)"
  for s in mariadb redis-server; do
    if systemctl list-unit-files 2>/dev/null | grep -q "^$s\.service"; then
      sudo -n systemctl stop "$s" >/dev/null 2>&1 || true
      sudo -n systemctl disable "$s" >/dev/null 2>&1 || true
      ok "اتوقف واتعطّل: $s"
    fi
  done
  if command -v apt-get >/dev/null 2>&1; then
    sudo -n DEBIAN_FRONTEND=noninteractive apt-get purge -y nginx nginx-common supervisor mariadb-server mariadb-client redis-server >/dev/null 2>&1 \
      && ok "اتشالت حزم nginx و supervisor و mariadb و redis" || warn "apt purge محتاج sudo أو فيه حزمة مش موجودة"
    [ -d /var/lib/mysql ] && { sudo -n rm -rf /var/lib/mysql && ok "اتشال مجلد بيانات mysql (/var/lib/mysql)"; }
    sudo -n DEBIAN_FRONTEND=noninteractive apt-get autoremove -y >/dev/null 2>&1 || true
  fi
fi

# ---------------------------------------------------------------- 2) قواعد البيانات
say "2) قواعد البيانات المعلقة"
if ! command -v mysql >/dev/null 2>&1; then
  info "mysql مش موجود — مفيش قواعد نمسحها."
else
  DBS="$(list_dbs)"
  if [ -z "$DBS" ]; then
    info "مفيش قواعد بيانات معلقة."
  else
    printf '%s\n' "$DBS" | sed 's/^/    هيمسح: /'
    for db in $DBS; do
      case "$db" in information_schema|mysql|performance_schema|sys) continue ;; esac
      if mysql_root -e "DROP DATABASE IF EXISTS \`$db\`" >/dev/null 2>&1; then ok "اتمسحت: $db"; else warn "مقدرتش أمسح $db"; fi
    done
  fi
fi

# ---------------------------------------------------------------- 3) redis
say "3) redis بتاع bench"
if command -v redis-cli >/dev/null 2>&1; then
  for p in 11000 13000; do
    if [ "$(redis-cli -p $p ping 2>/dev/null || true)" = "PONG" ]; then
      redis-cli -p $p shutdown nosave >/dev/null 2>&1 || true
      ok "اتوقف redis على $p"
    fi
  done
fi
if command -v pkill >/dev/null 2>&1; then
  if pkill -f "frappe-bench.*redis" >/dev/null 2>&1; then ok "اتوقفت أي عمليات redis تابعة للـbench"; else info "مفيش عمليات redis تابعة للـbench."; fi
fi

# ---------------------------------------------------------------- 4) الملفات
say "4) المجلدات والملفات"
if [ -d "$BENCH_DIR" ]; then
  rm -rf "$BENCH_DIR" && ok "اتشال: $BENCH_DIR" || warn "مقدرتش أشيل $BENCH_DIR"
else
  info "مفيش مجلد bench."
fi
[ -d "$H/frappe" ] && rmdir "$H/frappe" 2>/dev/null && ok "اتشال المجلد الفاضي: $H/frappe"
for d in "$SRC_DIR/frappe" "$SRC_DIR/erpnext" "$SRC_DIR/erpnext-main"; do
  if [ -d "$d" ]; then rm -rf "$d" && ok "اتشال: $d"; else info "مفيش: $d"; fi
done
for d in "$SRC_DIR"/erpnext-customizations.*; do
  [ -d "$d" ] && { rm -rf "$d" && ok "اتشال مؤقت: $d"; }
done
[ -d "$SRC_DIR" ] && rmdir "$SRC_DIR" 2>/dev/null && ok "اتشال المجلد الفاضي: $SRC_DIR"
[ -f "$H/doctor.sh" ] && { rm -f "$H/doctor.sh" && ok "اتشال: $H/doctor.sh"; }

# ---------------------------------------------------------------- 5) .profile و WSL
say "5) إعداد التشغيل التلقائي و WSL"
if grep -qs "$MARK_BEGIN" "$PROFILE" 2>/dev/null; then
  cp "$PROFILE" "$PROFILE.bak.$(date +%Y%m%d_%H%M%S)" 2>/dev/null || true
  awk -v b="$MARK_BEGIN" -v e="$MARK_END" '
    index($0,b){skip=1; next}
    index($0,e){skip=0; next}
    !skip{print}
  ' "$PROFILE" > "$PROFILE.tmp.$$" && mv "$PROFILE.tmp.$$" "$PROFILE" && ok "اتشال بلوك التشغيل التلقائي من $PROFILE (فيه نسخة .bak)"
else
  info "مفيش بلوك تشغيل تلقائي في $PROFILE."
fi
if [ -f "$WSLCONF" ] && grep -qs '^[[:space:]]*systemd[[:space:]]*=[[:space:]]*true' "$WSLCONF"; then
  if sudo -n cp "$WSLCONF" "$WSLCONF.bak.$(date +%Y%m%d_%H%M%S)" 2>/dev/null \
     && sudo -n sed -i '/^[[:space:]]*systemd[[:space:]]*=[[:space:]]*true/d' "$WSLCONF" 2>/dev/null; then
    ok "اتشال systemd=true من $WSLCONF (فيه نسخة .bak)"
    warn "من PowerShell مرة واحدة: wsl --shutdown"
  else
    warn "مقدرتش أعدّل $WSLCONF (محتاج sudo)"
  fi
else
  info "مفيش systemd=true في $WSLCONF."
fi

echo
# ---------------------------------------------------------------- 6) ويندوز (Startup)
say "6) تشغيل تلقائي من ويندوز (ملف Startup)"
WIN_REMOVED=0
for d in /mnt/c/Users/*/AppData/Roaming/Microsoft/Windows/Start?Menu/Programs/Startup; do
  [ -d "$d" ] || continue
  for f in "$d"/start-erpnext*.vbs "$d"/*erpnext* "$d"/*ERPNext*; do
    [ -e "$f" ] || continue
    rm -f "$f" && ok "اتشال من Startup: $f" && WIN_REMOVED=1
  done
done
if [ "$WIN_REMOVED" = 0 ]; then info "مفيش ملف Startup بتاعنا (أو مش WSL)."; fi
info "لو فيه Scheduled Task أو اختصار VirtualBox: من PowerShell: powershell -ExecutionPolicy Bypass -File reset-windows.ps1"

say "خلصنا"
echo "  اتمسح. شغّل المثبت من الأول."
echo "  (لو عايز الجهاز نضيف من mariadb و redis و nginx كمان: bash reset-erpnext.sh --full)"
echo "  ملاحظة: ملف الباسوردات $H/erpnext-passwords.txt لسه موجود — امسحه لو مش عايزه."
