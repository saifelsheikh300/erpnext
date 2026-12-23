#!/usr/bin/env bash
# يفتح ERPNext من بره البيت عن طريق Tailscale Serve على المنفذ 8000 (خاص بالشبكة)،
# وبيعرض Funnel كخيار عام من غير ما يفعّله.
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

say "الوصول من بره (Tailscale Serve على المنفذ $PORT)"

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

# 4) Tailscale Serve — خاص بالشبكة (الافتراضي)
serve_url() {
  sudo tailscale serve status --json 2>/dev/null \
    | grep -Eo 'https://[^"]+' | head -n1 | sed -E 's#/+$##' || true
}

dns_name() {
  sudo tailscale status --json 2>/dev/null | python3 -c "
import json,sys
try:
    d=json.load(sys.stdin)
    name=(d.get('Self') or {}).get('DNSName') or ''
    print(name.rstrip('.'))
except Exception:
    pass
" 2>/dev/null || true
}

SERVE_URL=""
SERVE_NOTE=""
say "تفعيل Serve (خاص بحساب Tailscale)"
if ! command -v tailscale >/dev/null 2>&1; then
  SERVE_NOTE="Tailscale مش متثبت على الجهاز"
  warn "$SERVE_NOTE — الوصول من بره هيبقى بالطريقة اليدوية (شوف windows7.md قسم ١٤-ب)."
else
  SERVE_OUT="$(sudo tailscale serve --bg "$PORT" 2>&1 || true)"
  printf '%s\n' "$SERVE_OUT" | sed 's/^/    /'
  SERVE_URL="$(serve_url)"
  if [ -z "$SERVE_URL" ]; then
    _dns="$(dns_name)"
    [ -n "$_dns" ] && SERVE_URL="https://$_dns"
  fi
  if [ -z "$SERVE_URL" ]; then
    SERVE_NOTE="Serve مش راجع لينك. شوف: sudo tailscale serve status"
    warn "$SERVE_NOTE — التثبيت هيكمل عادي."
  elif printf '%s' "$SERVE_OUT" | grep -Eiq 'error|failed|not enabled|requires'; then
    SERVE_NOTE="Serve رجّع تحذير (شوف السطور اللي فوق) — اللينك تحت يمكن يشتغل ويمكن لأ."
    warn "$SERVE_NOTE"
  else
    ok "Serve شغال على المنفذ $PORT"
  fi
fi

# 5) Funnel (عام) — مش بنفعّله؛ بنعرضه كخيار بس
FUNNEL_URL="$(funnel_url)"
FUNNEL_ON="no"
if funnel_targets_port; then FUNNEL_ON="yes"; fi
if [ "$FUNNEL_ON" = "yes" ]; then
  warn "Funnel (وصول عام) مفعّل على الجهاز ده. الموقع فيه حسابات مالية — الأفضل تقفله بـ: sudo tailscale funnel --bg off"
fi

# 6) ملف الروابط
LINKS_FILE="$HOME/erpnext-links.txt"
{
  echo "# روابط الوصول لـERPNext — اتكتبت: $(date --iso-8601=seconds)"
  echo
  echo "من نفس الجهاز:          http://localhost:8000"
  if [ -n "$SERVE_URL" ]; then
    echo "داخل حساب Tailscale:    $SERVE_URL"
  else
    echo "داخل حساب Tailscale:    مش متاح — ${SERVE_NOTE:-شوف sudo tailscale serve status}"
  fi
  if [ "$FUNNEL_ON" = "yes" ]; then
    echo "عام (Funnel، مفعّل):    ${FUNNEL_URL:-شوف sudo tailscale funnel status}"
  else
    echo "عام (Funnel، مقفول):    شغّله بـ: sudo tailscale funnel --bg $PORT"
  fi
} > "$LINKS_FILE" 2>/dev/null || true

say "روابط الوصول"
echo "  من نفس الجهاز:        http://localhost:8000"
if [ -n "$SERVE_URL" ]; then
  echo "  داخل حساب Tailscale:  $SERVE_URL"
  echo "  (بيفتح من أي جهاز داخل نفس حساب Tailscale — خاص، مش على الإنترنت)"
  CODE="$(curl -sS -k -L --max-time 20 -o /dev/null -w '%{http_code}' "$SERVE_URL" 2>/dev/null || true)"
  if [ "$CODE" = "200" ]; then ok "لينك Serve بيرد HTTP 200"; else warn "لينك Serve رجّع HTTP ${CODE:-000}؛ جرّبه من الموبايل بعد شوية."; fi
else
  echo "  داخل حساب Tailscale:  مش متاح — ${SERVE_NOTE:-شوف sudo tailscale serve status}"
fi
echo "  عام (اختياري):        sudo tailscale funnel --bg $PORT"
echo "  تحذير: Funnel بيفتح الموقع على الإنترنت لأي حد يعرفه. اقفله بـ: sudo tailscale funnel --bg off"
echo "  الروابط محفوظة في:    $LINKS_FILE"
exit 0
