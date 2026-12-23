#!/usr/bin/env bash
# يفتح ERPNext من بره البيت عن طريق Tailscale Serve على المنفذ 8000 (خاص بالشبكة)،
# وبيعرض Funnel كخيار عام من غير ما يفعّله.
# الخطوة الوحيدة اللي محتاجة إيد المستخدم هي تسجيل الدخول بحساب Google في Tailscale.
# آمن إنك تشغّله أكتر من مرة: لو كل حاجة شغالة مش بيعمل حاجة.
set -Eeuo pipefail

PORT="${1:-8000}"
# كل نداء لـtailscale بيتلف بـtimeout. أي أمر بيستنى تفعيل من لوحة Tailscale
# أو شبكة بطيئة بيتقص عند المهلة دي، بنطبع السبب وبنكمّل — التثبيت مبيعلقش عليها.
TS_TIMEOUT="${ERP_TAILSCALE_TIMEOUT:-60}"

say()  { printf '\n==> %s\n' "$*"; }
ok()   { printf '  ✔ %s\n' "$*"; }
warn() { printf '  ⚠ %s\n' "$*"; }

ts() { # نداء tailscale بمهلة صريحة؛ بيرجع كود الأمر أو 124 لو عدّى المهلة
  timeout --signal=TERM --kill-after=10 "$TS_TIMEOUT" sudo tailscale "$@" 2>&1
}

ts_enable_link() { # يستخرج لينك التفعيل من رسالة tailscale
  printf '%s\n' "$1" | grep -Eo 'https://login\.tailscale\.com/[^[:space:]]+' \
    | head -n1 | sed -E 's/[),.]+$//' || true
}

ts_not_enabled() { # هل الرسالة بتقول إن الميزة مش مفعّلة على الحساب؟
  printf '%s\n' "$1" | grep -Eiq 'not enabled on your tailnet|is not enabled|Funnel is not enabled|Serve is not enabled'
}

review_note() { # بتتقرا في ملخص المثبت تحت «محتاج مراجعة»
  printf '%s\n' "$*" >> "$HOME/erpnext-review.txt" 2>/dev/null || true
}

ts_explain() { # $1 = كود الخروج  $2 = الأمر
  if [ "$1" -eq 124 ] || [ "$1" -eq 137 ]; then
    warn "tailscale $2 عدّى $TS_TIMEOUT ثانية ولسه معلّق — قصيناه وكمّلنا."
    return 0
  fi
  [ "$1" -ne 0 ] && warn "tailscale $2 رجّع كود $1 — كمّلنا."
  return 0
}

funnel_status_out() { ts funnel status 2>/dev/null || true; }

funnel_url() {
  funnel_status_out | grep -Eo 'https://[^[:space:]]+' | head -n1 | sed -E 's/[),]+$//; s#/$##' || true
}

funnel_targets_port() {
  funnel_status_out | grep -Fq "proxy http://127.0.0.1:$PORT"
}

tailscale_connected() {
  local st rc=0
  st="$(ts status)" || rc=$?
  if [ "$rc" -ne 0 ]; then return 1; fi
  if printf '%s\n' "$st" | grep -Eiq 'Tailscale is (stopped|starting up)|logged out|not logged in|NeedsLogin'; then
    return 1
  fi
  return 0
}

say "الوصول من بره (Tailscale Serve على المنفذ $PORT)"

# 1) التثبيت
if command -v tailscale >/dev/null 2>&1; then
  ok "Tailscale متثبت: $(timeout 30 tailscale version 2>/dev/null | head -n1 || echo غير معروف)"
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
  timeout 90 sudo systemctl enable --now tailscaled >/dev/null 2>&1 || true
  sleep 2
fi

# 3) تسجيل الدخول
if tailscale_connected; then
  ok "Tailscale متصل بالفعل"
else
  say "محتاج تسجيل دخول (مرة واحدة، بحساب Google)"
  UP_RC=0
  UP_OUT="$(ts up)" || UP_RC=$?
  printf '%s\n' "$UP_OUT" | sed 's/^/    /'
  LOGIN_URL="$(printf '%s\n' "$UP_OUT" | grep -Eo 'https://login\.tailscale\.com/[^[:space:]]+' | head -n1 | sed -E 's/[),]+$//' || true)"
  ts_explain "$UP_RC" "up"
  if [ -n "$LOGIN_URL" ]; then
    echo
    echo "  افتح الرابط ده في المتصفح وسجّل دخولك بحساب Google:"
    echo "  $LOGIN_URL"
    echo "  (مش هستنى هنا — كمّل التثبيت عادي، وبعد ما تسجّل الدخول شغّل السكريبت تاني لو حبيت.)"
  fi
  if ! tailscale_connected; then
    warn "Tailscale لسه مش متصل. الوصول من بره هيتخطى دلوقتي، وباقي التثبيت شغال عادي."
    review_note "الوصول من بره: Tailscale مش متصل — سجّل الدخول وبعدها: sudo tailscale serve --bg $PORT"
    echo "  بعد تسجيل الدخول: sudo tailscale serve --bg $PORT"
    exit 0
  fi
  ok "Tailscale اتصل"
fi

# 4) Tailscale Serve — خاص بالشبكة (الافتراضي)
serve_url() {
  ts serve status --json 2>/dev/null \
    | grep -Eo 'https://[^"]+' | head -n1 | sed -E 's#/+$##' || true
}

dns_name() {
  ts status --json 2>/dev/null | python3 -c "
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
SERVE_DISABLED=0
say "تفعيل Serve (خاص بحساب Tailscale)"
if ! command -v tailscale >/dev/null 2>&1; then
  SERVE_NOTE="Tailscale مش متثبت على الجهاز"
  review_note "الوصول من بره: Tailscale مش متثبت"
  warn "$SERVE_NOTE — الوصول من بره هيبقى بالطريقة اليدوية (شوف windows7.md قسم ١٤-ب)."
else
  SERVE_RC=0
  SERVE_OUT="$(ts serve --bg "$PORT")" || SERVE_RC=$?
  printf '%s\n' "$SERVE_OUT" | sed 's/^/    /'
  if ts_not_enabled "$SERVE_OUT"; then
    SERVE_DISABLED=1
    SERVE_NOTE="Serve مش مفعّل على حساب Tailscale"
    ENABLE_LINK="$(ts_enable_link "$SERVE_OUT")"
    warn "Tailscale Serve مش مفعّل على حسابك — محتاج تفعيل مرة واحدة."
    if [ -n "$ENABLE_LINK" ]; then
      echo "  فعّله من اللينك ده:"
      echo "  $ENABLE_LINK"
    fi
    echo "  أو من لوحة Tailscale: https://login.tailscale.com/admin/dns (فعّل HTTPS)"
    echo "  (مش هستنى — التثبيت هيكمل، وبعد التفعيل شغّل: sudo tailscale serve --bg $PORT)"
    review_note "الوصول من بره: Serve مش مفعّل — فعّله من https://login.tailscale.com/admin/dns وبعدها: sudo tailscale serve --bg $PORT"
  elif [ "$SERVE_RC" -eq 124 ] || [ "$SERVE_RC" -eq 137 ]; then
    SERVE_NOTE="tailscale serve عدّى $TS_TIMEOUT ثانية ولسه معلّق (ممكن يكون مستني تفعيل HTTPS في لوحة Tailscale)"
    warn "$SERVE_NOTE — كمّلنا. جرّبه بعدين: sudo tailscale serve --bg $PORT"
    review_note "الوصول من بره: tailscale serve عدّى المهلة — جرّب: sudo tailscale serve --bg $PORT"
  elif [ "$SERVE_RC" -ne 0 ]; then
    SERVE_NOTE="tailscale serve رجّع كود $SERVE_RC"
    warn "$SERVE_NOTE — كمّلنا. جرّبه بعدين: sudo tailscale serve --bg $PORT"
    review_note "الوصول من بره: tailscale serve فشل (كود $SERVE_RC) — جرّب: sudo tailscale serve --bg $PORT"
  fi
  if [ "${SERVE_DISABLED:-0}" = "1" ]; then
    SERVE_URL=""
  else
    SERVE_URL="$(serve_url)"
    if [ -z "$SERVE_URL" ]; then
      _dns="$(dns_name)"
      [ -n "$_dns" ] && SERVE_URL="https://$_dns"
    fi
  fi
  if [ -z "$SERVE_URL" ] && [ "${SERVE_DISABLED:-0}" != "1" ]; then
    SERVE_NOTE="Serve مش راجع لينك. شوف: sudo tailscale serve status"
    review_note "الوصول من بره: مفيش لينك Serve — شوف: sudo tailscale serve status"
    warn "$SERVE_NOTE — التثبيت هيكمل عادي."
  elif [ "${SERVE_DISABLED:-0}" != "1" ] && printf '%s' "$SERVE_OUT" | grep -Eiq 'error|failed|requires'; then
    SERVE_NOTE="Serve رجّع تحذير (شوف السطور اللي فوق) — اللينك تحت يمكن يشتغل ويمكن لأ."
    warn "$SERVE_NOTE"
  elif [ "${SERVE_DISABLED:-0}" != "1" ]; then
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
  if [ -n "$SERVE_NOTE" ]; then
    echo "  ملاحظة: اللينك ده لسه مش مأكد إنه شغال — $SERVE_NOTE"
  fi
  CODE="$(curl -sS -k -L --max-time 20 -o /dev/null -w '%{http_code}' "$SERVE_URL" 2>/dev/null || true)"
  if [ "$CODE" = "200" ]; then ok "لينك Serve بيرد HTTP 200"; else warn "لينك Serve رجّع HTTP ${CODE:-000}؛ جرّبه من الموبايل بعد شوية."; fi
else
  echo "  داخل حساب Tailscale:  مش متاح — ${SERVE_NOTE:-شوف sudo tailscale serve status}"
fi
echo "  عام (اختياري):        sudo tailscale funnel --bg $PORT"
echo "  تحذير: Funnel بيفتح الموقع على الإنترنت لأي حد يعرفه. اقفله بـ: sudo tailscale funnel --bg off"
echo "  لو طلع «Funnel is not enabled on your tailnet»: فعّله من https://login.tailscale.com/admin/dns (أو من اللينك اللي في الرسالة)."
echo "  الروابط محفوظة في:    $LINKS_FILE"
exit 0
