#!/usr/bin/env bash
# enable-autostart.sh - يخلي ERPNext يقوم لوحده بعد ريستارت الجهاز (WSL/أوبونتو)
# الاستخدام:  bash enable-autostart.sh      (هيطلب باسورد sudo مرة واحدة)
# آمن لو اتشغّل أكتر من مرة.
set -uo pipefail

ok()   { printf '  + %s\n' "$*"; }
warn() { printf '  ! %s\n' "$*"; }
bad()  { printf '  x %s\n' "$*"; }

while [ $# -gt 0 ]; do
  case "$1" in
    --bench-dir) BENCH_DIR="${2:-}"; shift 2 ;;
    *) shift ;;
  esac
done

find_bench() {
  local d
  for d in "${BENCH_DIR:-}" "$HOME/frappe/frappe-bench" "$HOME/bench/frappe-bench" \
           /home/*/frappe/frappe-bench /home/*/bench/frappe-bench \
           "$HOME"/*/frappe-bench /root/frappe/frappe-bench; do
    [ -n "$d" ] || continue
    if [ -d "$d/apps" ] && [ -x "$d/env/bin/python" ]; then printf '%s\n' "$d"; return 0; fi
  done
  return 1
}

BENCH_DIR="$(find_bench || true)"
if [ -z "${BENCH_DIR:-}" ]; then
  bad "مش لاقي bench. دوّرت في:"
  for d in "$HOME/frappe/frappe-bench" "$HOME/bench/frappe-bench" /home/*/frappe/frappe-bench "$HOME"/*/frappe-bench; do
    printf '      - %s\n' "$d"
  done
  bad "حدد المسار: BENCH_DIR=/path/to/frappe-bench bash enable-autostart.sh"
  exit 1
fi
ok "المسار: $BENCH_DIR"

if [ "$(id -u)" != "0" ]; then
  warn "محتاج صلاحيات root — هيطلب منك باسورد sudo مرة واحدة"
  exec sudo bash "$0" --bench-dir "$BENCH_DIR"
fi

OWNER_HOME="$(printf '%s' "$BENCH_DIR" | sed -n 's#^\(/home/[^/]*\)/.*#\1#p')"
[ -n "${OWNER_HOME:-}" ] || OWNER_HOME="$HOME"
OWNER_USER="$(basename "$OWNER_HOME")"

SYSTEMD=0
if command -v systemctl >/dev/null 2>&1 && [ "$(ps -p 1 -o comm= 2>/dev/null)" = "systemd" ]; then SYSTEMD=1; fi

if [ "$SYSTEMD" = 1 ]; then
  ok "systemd شغال"
  for u in mariadb erpnext-redis erpnext erpnext-worker erpnext-scheduler; do
    if systemctl list-unit-files --no-legend "$u.service" 2>/dev/null | grep -q .; then
      if systemctl enable "$u" >/dev/null 2>&1; then ok "$u مفعّل"; else warn "مقدرتش أفعّل $u"; fi
    else
      warn "الوحدة $u مش موجودة (شغّل المثبت الأول)"
    fi
  done
else
  warn "systemd مش شغال — هستخدم البديل في ~/.profile"
fi

CONF=/etc/wsl.conf
if [ -n "${WSL_DISTRO_NAME:-}" ] || [ -d /run/WSL ] || [ -f "$CONF" ]; then
  if grep -qs '^[[:space:]]*systemd[[:space:]]*=[[:space:]]*true' "$CONF" 2>/dev/null; then
    ok "systemd=true موجود في /etc/wsl.conf"
  else
    printf '\n[boot]\nsystemd=true\n' >> "$CONF" 2>/dev/null \
      && { ok "اتضاف systemd=true في /etc/wsl.conf"; WSL_CONF_CHANGED=1; } \
      || warn "مقدرتش أكتب $CONF"
  fi
fi

if [ "$SYSTEMD" != 1 ]; then
  PROFILE="$OWNER_HOME/.profile"
  MARK="# >>> erpnext autostart >>>"
  if grep -qs "$MARK" "$PROFILE" 2>/dev/null; then
    ok "أمر التشغيل موجود خلاص في $PROFILE"
  else
    mkdir -p "$BENCH_DIR/logs"
    {
      printf '\n%s\n' "$MARK"
      printf 'if [ -z "${ERP_NEXT_STARTED:-}" ] && ! (echo > /dev/tcp/127.0.0.1/8000) 2>/dev/null; then\n'
      printf '  export ERP_NEXT_STARTED=1\n'
      printf '  (cd "%s" && nohup bench start > "%s/logs/bench-start.log" 2>&1 &)\n' "$BENCH_DIR" "$BENCH_DIR"
      printf 'fi\n# <<< erpnext autostart <<<\n'
    } >> "$PROFILE"
    chown "$OWNER_USER":"$OWNER_USER" "$PROFILE" 2>/dev/null || true
    ok "اتضاف أمر تشغيل في $PROFILE"
  fi
fi

echo
if [ "${WSL_CONF_CHANGED:-0}" = "1" ]; then
  echo "  خطوة مرة واحدة من PowerShell:  wsl --shutdown"
  echo "  (عشان systemd يشتغل بالملف الجديد؛ بعده WSL والخدمات هيقوموا لوحدهم)"
fi
echo "  للتأكد (من PowerShell):"
echo "    wsl -d <اسم-التوزيعة> -- curl -s -o /dev/null -w \"%{http_code}\" http://localhost:8000"
echo "  المتوقع 200. لو مش 200:"
echo "    wsl -d <اسم-التوزيعة> -u root -- systemctl start mariadb erpnext-redis erpnext erpnext-worker erpnext-scheduler"
