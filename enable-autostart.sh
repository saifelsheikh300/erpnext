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

CONF=/etc/wsl.conf
if [ -n "${WSL_DISTRO_NAME:-}" ] || [ -d /run/WSL ] || [ -f "$CONF" ]; then
  if grep -qs '^[[:space:]]*systemd[[:space:]]*=[[:space:]]*true' "$CONF" 2>/dev/null; then
    ok "systemd=true موجود في /etc/wsl.conf"
  else
    printf '\n[boot]\nsystemd=true\n' | sudo tee -a "$CONF" >/dev/null 2>&1 \
      && ok "اتضاف systemd=true في /etc/wsl.conf (محتاج wsl --shutdown مرة من ويندوز)" \
      || warn "مقدرتش أكتب $CONF (محتاج sudo)"
  fi
fi

if [ "$SYSTEMD" != 1 ]; then
  PROFILE="$HOME/.profile"
  MARK="# >>> erpnext autostart >>>"
  if grep -qs "$MARK" "$PROFILE" 2>/dev/null; then
    ok "أمر التشغيل موجود خلاص في ~/.profile"
  else
    mkdir -p "$BENCH_DIR/logs"
    {
      printf '\n%s\n' "$MARK"
      printf 'if [ -z "${ERP_NEXT_STARTED:-}" ] && ! (echo > /dev/tcp/127.0.0.1/8000) 2>/dev/null; then\n'
      printf '  export ERP_NEXT_STARTED=1\n'
      printf '  (cd "%s" && nohup bench start > "%s/logs/bench-start.log" 2>&1 &)\n' "$BENCH_DIR" "$BENCH_DIR"
      printf 'fi\n# <<< erpnext autostart <<<\n'
    } >> "$PROFILE" && ok "اتضاف أمر تشغيل في ~/.profile" || warn "مقدرتش أكتب في ~/.profile"
  fi
fi

echo
echo "  بعد الريستارت اتأكد بالأمر ده (من ويندوز):"
echo "    wsl -d <اسم-التوزيعة> -- curl -s -o /dev/null -w '%{http_code}\\n' http://localhost:8000"
echo "  المتوقع: 200. لو مش 200: journalctl -u erpnext -n 40 --no-pager"
