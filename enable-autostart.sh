#!/usr/bin/env bash
# enable-autostart.sh - يخلي ERPNext يقوم لوحده بعد ريستارت الجهاز (WSL/أوبونتو)
# آمن لو اتشغّل أكتر من مرة. الاستخدام:  bash enable-autostart.sh
set -uo pipefail

ok()   { printf '  + %s\n' "$*"; }
warn() { printf '  ! %s\n' "$*"; }
bad()  { printf '  x %s\n' "$*"; }

BENCH_DIR="${BENCH_DIR:-$HOME/frappe/frappe-bench}"
for d in "$BENCH_DIR" "$HOME/frappe/frappe-bench" "$HOME/bench/frappe-bench" "$HOME"/*/frappe-bench; do
  [ -d "$d/apps" ] && [ -x "$d/env/bin/python" ] && { BENCH_DIR="$d"; break; }
done
if [ ! -d "$BENCH_DIR/apps" ]; then
  bad "مش لاقي bench. حدد المسار: BENCH_DIR=/path/to/frappe-bench bash enable-autostart.sh"
  exit 1
fi
ok "المسار: $BENCH_DIR"

SYSTEMD=0
if command -v systemctl >/dev/null 2>&1 && [ "$(ps -p 1 -o comm= 2>/dev/null)" = "systemd" ]; then SYSTEMD=1; fi

if [ "$SYSTEMD" = 1 ]; then
  ok "systemd شغال"
  for u in mariadb erpnext-redis erpnext erpnext-worker erpnext-scheduler; do
    if systemctl list-unit-files --no-legend "$u.service" 2>/dev/null | grep -q .; then
      if sudo -n systemctl enable "$u" >/dev/null 2>&1; then ok "$u مفعّل"; else warn "مقدرتش أفعّل $u (محتاج sudo)"; fi
    else
      warn "الوحدة $u مش موجودة"
    fi
  done
else
  warn "systemd مش شغال في التوزيعة دي"
fi
