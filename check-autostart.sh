#!/usr/bin/env bash
# check-autostart.sh — يقولك بالظبط إيه الشغال وإيه الناقص في التشغيل التلقائي.
# بيشتغل جوه أوبونتو (WSL أو لينكس عادي). للجانب الويندوزي: check-autostart.ps1
set -uo pipefail

SERVICES="erpnext erpnext-redis erpnext-worker erpnext-scheduler"
BENCH_DIR="${BENCH_DIR:-$HOME/frappe/frappe-bench}"
PORT="${PORT:-8000}"
MISSING=0
IS_WSL=0
grep -qi microsoft /proc/version 2>/dev/null && IS_WSL=1

ok()   { printf '  \u2714 %s\n' "$*"; }
bad()  { printf '  \u2716 %s\n' "$*"; MISSING=$((MISSING+1)); }
warn() { printf '  \u26a0 %s\n' "$*"; }
fix()  { printf '      الحل: %s\n' "$*"; }
say()  { printf '\n==> %s\n' "$*"; }

say "1) systemd (اللي بيقوم الخدمات لوحدها)"
if [ "$(ps -p 1 -o comm= 2>/dev/null | tr -d ' ')" = "systemd" ]; then
  ok "systemd شغال كـ PID 1"
else
  bad "systemd مش شغال — الخدمات مش هتقوم لوحدها"
  if [ "$IS_WSL" = 1 ]; then
    fix "اتأكد إن /etc/wsl.conf فيه [boot] و systemd=true، وبعدها من PowerShell: wsl --shutdown ثم افتح Ubuntu تاني"
  else
    fix "sudo systemctl daemon-reexec && sudo systemctl start dbus"
  fi
fi

if [ "$IS_WSL" = 1 ]; then
  say "2) إعداد WSL"
  if grep -qs '^[[:space:]]*systemd[[:space:]]*=[[:space:]]*true' /etc/wsl.conf 2>/dev/null; then
    ok "systemd=true موجود في /etc/wsl.conf"
  else
    bad "systemd=true مش موجود في /etc/wsl.conf"
    fix "bash ~/enable-autostart.sh (أو: sudo bash -c 'printf \"[boot]\\nsystemd=true\\n\" >> /etc/wsl.conf')"
  fi
  VBS_FOUND=0
  for d in /mnt/c/Users/*/AppData/Roaming/Microsoft/Windows/Start?Menu/Programs/Startup; do
    [ -d "$d" ] || continue
    for f in "$d"/start-erpnext*.vbs; do
      [ -e "$f" ] && { ok "ملف Startup موجود: $f"; VBS_FOUND=1; }
    done
  done
  if [ "$VBS_FOUND" = 0 ]; then
    bad "ملف التشغيل مع ويندوز (start-erpnext-on-logon.vbs) مش موجود في Startup"
    fix "bash ~/enable-autostart.sh — أو انسخه يدويًا من install/start-erpnext-on-logon.vbs لمجلد Startup (shell:startup)"
  fi
fi

say "3) الخدمات"
for s in $SERVICES; do
  if systemctl list-unit-files 2>/dev/null | grep -q "^$s\.service"; then
    if systemctl is-enabled --quiet "$s" 2>/dev/null; then ok "$s: enabled"; else
      bad "$s: مش enabled"; fix "sudo systemctl enable $s"
    fi
    if systemctl is-active --quiet "$s" 2>/dev/null; then ok "$s: active"; else
      bad "$s: مش active"; fix "sudo systemctl restart $s && sudo journalctl -u $s -n 30 --no-pager"
    fi
  else
    bad "$s: الوحدة مش متسطّبة أصلًا"
    fix "التثبيت لسه ما كملش — شغّل المثبت تاني وهو هيكمّل"
  fi
done

say "4) السايت على المنفذ $PORT"
CODE=$(curl -s -o /dev/null -w '%{http_code}' --max-time 15 "http://localhost:$PORT" 2>/dev/null || echo 000)
if [ "$CODE" = "200" ]; then ok "http://localhost:$PORT بيرد 200"; else
  bad "http://localhost:$PORT بيرد $CODE"
  fix "bash ~/doctor.sh"
fi

say "الخلاصة"
if [ "$MISSING" = 0 ]; then
  echo "  كله تمام: الجهاز هيفتح ERPNext لوحده بعد أي restart."
else
  echo "  فيه $MISSING بند محتاج إصلاح — الحلول مكتوبة فوق جنب كل بند."
  echo "  لو عايز إصلاح تلقائي: bash ~/doctor.sh (بدون --no-repair)"
fi
[ "$MISSING" = 0 ]
