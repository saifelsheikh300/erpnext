#!/usr/bin/env bash
# يفتح ERPNext من بره البيت عن طريق Tailscale Funnel على المنفذ 8000.
# الخطوة الوحيدة اللي محتاجة إيد المستخدم هي تسجيل الدخول بحساب Google في Tailscale.
# آمن إنك تشغّله أكتر من مرة: لو كل حاجة شغالة مش بيعمل حاجة.
set -Eeuo pipefail

PORT="${1:-8000}"
LOGIN_WAIT="${ERP_TAILSCALE_LOGIN_WAIT:-300}"

say()  { printf '\n==> %s\n' "$*"; }
ok()   { printf '  ✔ %s\n' "$*"; }
warn() { printf '  ⚠ %s\n' "$*"; }

funnel_url() {
  sudo tailscale funnel status 2>/dev/null \
    | grep -Eo 'https://[^[:space:]]+' | head -n1 | sed -E 's/[),]+$//; s#/$##' || true
}

funnel_targets_port() {
  sudo tailscale funnel status 2>/dev/null | grep -Fq "proxy http://127.0.0.1:$PORT"
}

tailscale_connected() {
  local st
  st="$(sudo tailscale status 2>&1)" || return 1
  if printf '%s\n' "$st" | grep -Eiq 'Tailscale is (stopped|starting up)|logged out|not logged in|NeedsLogin'; then
    return 1
  fi
  return 0
}

say "الوصول من بره (Tailscale Funnel على المنفذ $PORT)"

# 1) التثبيت
if command -v tailscale >/dev/null 2>&1; then
  ok "Tailscale متثبت: $(tailscale version 2>/dev/null | head -n1)"
else
  if ! curl -fsS --connect-timeout 8 --max-time 15 -o /dev/null https://tailscale.com/install.sh 2>/dev/null; then
    warn "مش قادر أوصل بموقع Tailscale. تخطيت الرابط الخارجي، وباقي التثبيت شغال عادي."
    exit 0
  fi
  if curl -fsSL --connect-timeout 8 --max-time 120 https://tailscale.com/install.sh | sudo sh; then
    hash -r || true
    ok "Tailscale اتثبت"
  else
    warn "تثبيت Tailscale فشل. تخطيت الرابط الخارجي، وباقي التثبيت شغال عادي."
    exit 0
  fi
fi

# 2) الخدمة شغالة
if command -v systemctl >/dev/null 2>&1 && [ "$(ps -p 1 -o comm= 2>/dev/null)" = "systemd" ]; then
  sudo systemctl enable --now tailscaled >/dev/null 2>&1 || true
  sleep 2
fi

# 3) تسجيل الدخول
if tailscale_connected; then
  ok "Tailscale متصل بالفعل"
else
  say "محتاج تسجيل دخول (مرة واحدة، بحساب Google)"
  UP_OUT="$(sudo tailscale up 2>&1 || true)"
  printf '%s\n' "$UP_OUT" | sed 's/^/    /'
  LOGIN_URL="$(printf '%s\n' "$UP_OUT" | grep -Eo 'https://login\.tailscale\.com/[^[:space:]]+' | head -n1 | sed -E 's/[),]+$//' || true)"
  if [ -n "$LOGIN_URL" ]; then
    echo
    echo "  افتح الرابط ده في المتصفح وسجّل دخولك بحساب Google:"
    echo "  $LOGIN_URL"
    echo
    if [ -t 0 ]; then
      printf '  هستنى لحد %s ثانية لحد ما تخلص. (Enter = من غير انتظار) ' "$LOGIN_WAIT"
      if read -r -t "$LOGIN_WAIT" _ 2>/dev/null; then
        :
      else
        printf '\n'
      fi
    else
      echo "  (مفيش تيرمنال تفاعلي: مش هستنى. سجّل الدخول وبعدها شغّل السكريبت تاني.)"
      exit 0
    fi
  fi
  if ! tailscale_connected; then
    warn "Tailscale لسه مش متصل. سجّل الدخول من الرابط اللي فوق وبعدها شغّل السكريبت تاني — باقي التثبيت شغال عادي."
    exit 0
  fi
  ok "Tailscale اتصل"
fi

# 4) Funnel على المنفذ
if funnel_targets_port && [ -n "$(funnel_url)" ]; then
  ok "Funnel شغال بالفعل على المنفذ $PORT"
else
  if funnel_targets_port; then
    warn "Funnel متظبط على المنفذ $PORT بس مش قادر أقرأ اللينك؛ هستخدم tailscale status."
  else
    FUNNEL_OUT="$(sudo tailscale funnel --bg "$PORT" 2>&1 || true)"
    printf '%s\n' "$FUNNEL_OUT" | sed 's/^/    /'
    if ! funnel_targets_port; then
      warn "تفعيل Funnel فشل. لو الرسالة بتطلب تفعيل Funnel من لوحة Tailscale، وافق هناك وشغّل: sudo tailscale funnel --bg $PORT"
      exit 0
    fi
  fi
fi

URL="$(funnel_url)"
if [ -z "$URL" ]; then
  DNS_NAME="$(sudo tailscale status --json 2>/dev/null | python3 -c "
import json,sys
try:
    d=json.load(sys.stdin)
    name=(d.get('Self') or {}).get('DNSName') or ''
    print(name.rstrip('.'))
except Exception:
    pass
" || true)"
  [ -n "$DNS_NAME" ] && URL="https://$DNS_NAME"
fi

if [ -z "$URL" ]; then
  warn "Funnel شغال بس مش قادر أطلع اللينك. شوف: sudo tailscale funnel status"
  exit 0
fi

# 5) تأكيد إنه بيرد
CODE="$(curl -sS -L --max-time 20 -o /dev/null -w '%{http_code}' "$URL" 2>/dev/null || true)"
say "لينك الموبايل"
echo "  $URL"
if [ "$CODE" = "200" ]; then
  ok "الرابط بيرد HTTP 200"
else
  warn "الرابط رجّع HTTP ${CODE:-000}. ممكن يكون الموقع نفسه مش شغال على المنفذ $PORT، أو Funnel لسه بيسخّن. جرّبه من الموبايل بعد شوية."
fi
echo "  الفانر شغال في الخلفية (--bg) وبيقعد بعد إعادة التشغيل مع خدمة tailscaled."
exit 0
