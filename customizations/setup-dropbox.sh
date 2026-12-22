#!/usr/bin/env bash
# خطوة اختيارية: تفعيل النسخ الاحتياطي على Dropbox.
# بتسأل سؤال واحد بس، ولو الإجابة لا (أو مفيش تيرمنال تفاعلي) بتخرج بهدوء من غير أي تحذير.
# مفيش أي بيانات اعتماد في الكود: الـapp key/secret بيتكتبوا في site_config.json على الجهاز،
# والتوكنات بتحفظها frappe في DocType «Dropbox Settings».
set -Eeuo pipefail

SITE="${1:?usage: setup-dropbox.sh <site> <bench-dir>}"
BENCH_DIR="${2:?usage: setup-dropbox.sh <site> <bench-dir>}"

say()  { printf '\n==> %s\n' "$*"; }
ok()   { printf '  ✔ %s\n' "$*"; }
warn() { printf '  ⚠ %s\n' "$*"; }

if [ "${ERP_INSTALL_NO_PROMPT:-0}" = "1" ] || [ ! -t 0 ]; then
  echo "  (تخطي سؤال Dropbox: مفيش تيرمنال تفاعلي. النسخ المحلي شغال لوحده.)"
  exit 0
fi

printf '\n  تحب نفعّل النسخ على Dropbox؟ (y/n) '
answer=""
read -r answer || answer=""
case "$answer" in
  y|Y|yes|YES) ;;
  *) echo "  تمام، مفيش Dropbox. النسخ المحلي شغال لوحده كل 12 ساعة."; exit 0 ;;
esac

say "خطوات إنشاء تطبيق Dropbox (مرة واحدة، بحسابك انت)"
cat <<'STEPS'
  1) افتح https://www.dropbox.com/developers/apps واضغط Create app.
  2) اختار Scoped access، ونوع الوصول: Full Dropbox أو App folder (اللي تحبه).
  3) من تبويب Permissions فعّل: files.content.write و files.content.read و files.metadata.read، واضغط Submit.
  4) من تبويب Settings هات App key و App secret.
  5) في نفس الصفحة، تحت OAuth 2، حط Redirect URI:
STEPS
SITE_URL="$(cd "$BENCH_DIR" && bench --site "$SITE" execute frappe.utils.get_url 2>/dev/null || true)"
[ -n "$SITE_URL" ] || SITE_URL="http://localhost:8000"
echo "     $SITE_URL/api/method/frappe.integrations.doctype.dropbox_settings.dropbox_settings.dropbox_auth_finish"
echo
echo "  ملاحظة: المتصفح لازم يوصل للموقع بالعنوان ده وقت الموافقة."

printf '  App key: '
APP_KEY=""
read -r APP_KEY || APP_KEY=""
printf '  App secret (مش هيظهر وانت بتكتب): '
APP_SECRET=""
read -rs APP_SECRET || APP_SECRET=""
printf '\n'

if [ -z "$APP_KEY" ] || [ -z "$APP_SECRET" ]; then
  warn "مفيش app key/secret. مش هفعّل Dropbox، والنسخ المحلي شغال زي ما هو."
  exit 0
fi

if ! (cd "$BENCH_DIR" && bench --site "$SITE" set-config dropbox_access_key "$APP_KEY" >/dev/null \
      && bench --site "$SITE" set-config dropbox_secret_key "$APP_SECRET" >/dev/null); then
  warn "تعذر حفظ بيانات تطبيق Dropbox في site_config.json. النسخ المحلي شغال زي ما هو."
  exit 0
fi
ok "بيانات تطبيق Dropbox اتحفظت محليًا في site_config.json (مش في الريبو)."

AUTH_OUT="$(cd "$BENCH_DIR" && bench --site "$SITE" execute frappe.integrations.doctype.dropbox_settings.dropbox_settings.get_dropbox_authorize_url 2>&1 || true)"
AUTH_URL="$(printf '%s\n' "$AUTH_OUT" | tr -d "'" | sed -n 's/.*auth_url[": ]*\(https:\/\/[^",} ]*\).*/\1/p' | head -n 1)"
if [ -z "$AUTH_URL" ]; then
  warn "مقدرتش أطلع لينك الموافقة. تقدر تعملها من الشاشة: Dropbox Settings ثم Allow Dropbox Access."
  printf '%s\n' "$AUTH_OUT" | tail -n 3 | sed 's/^/    /'
  exit 0
fi

say "افتح اللينك ده ووافق بحسابك، وبعد ما تخلص ارجع هنا"
echo "  $AUTH_URL"
printf '  اضغط Enter بعد ما تخلص الموافقة: '
read -r _ || true

if ! (cd "$BENCH_DIR" && bench --site "$SITE" execute frappe.client.set_value --kwargs \
      '{"doctype":"Dropbox Settings","name":"Dropbox Settings","fieldname":{"enabled":1,"file_backup":1,"backup_frequency":"Daily"}}' >/dev/null 2>&1); then
  warn "تعذر تفعيل Dropbox Settings. فعّلها من الشاشة: Dropbox Settings ثم Enable."
  exit 0
fi
ok "Dropbox Settings اتفعّلت (نسخة يومية + الملفات)."

say "اختبار رفع نسخة واحدة على Dropbox"
if (cd "$BENCH_DIR" && bench --site "$SITE" execute frappe.integrations.doctype.dropbox_settings.dropbox_settings.take_backup_to_dropbox); then
  ok "الرفع على Dropbox اشتغل. النسخ اليومي هيكمل لوحده من scheduler البرنامج."
else
  warn "الرفع على Dropbox فشل. النسخ المحلي شغال، وتقدر تعيد المحاولة من Dropbox Settings."
fi
exit 0
