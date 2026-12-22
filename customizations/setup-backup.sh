#!/usr/bin/env bash
# Install the one-shot runner, set up private rclone credentials, and test the first backup.
set -Eeuo pipefail

SITE="${1:?usage: setup-backup.sh <site> <bench-dir>}"
BENCH_DIR="${2:?usage: setup-backup.sh <site> <bench-dir>}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RUNNER_DIR="$HOME/.local/bin"
RUNNER="$RUNNER_DIR/erpnext-backup-to-drive"
RCLONE_CONFIG="$HOME/.config/rclone/rclone.conf"
export RCLONE_CONFIG

say() { printf '\n==> %s\n' "$*"; }
warn() { printf '⚠ %s\n' "$*"; }

say "إعداد النسخ الاحتياطي في ERPNext"
mkdir -p "$RUNNER_DIR" "$(dirname "$RCLONE_CONFIG")"
chmod 700 "$(dirname "$RCLONE_CONFIG")"
install -m 755 "$HERE/backup-to-drive.sh" "$RUNNER"
if ! (cd "$BENCH_DIR" && bench --site "$SITE" execute accounting_extras.backup.ensure_backup_settings); then
  warn "تعذر إنشاء إعدادات Backup Settings بعد الترحيل؛ لا يوجد رفع أو حذف."
  exit 0
fi
SETTINGS_OUTPUT="$(cd "$BENCH_DIR" && bench --site "$SITE" execute accounting_extras.backup.get_settings 2>/dev/null)" || {
  warn "تعذر قراءة إعدادات Backup Settings؛ لا يوجد رفع أو حذف."
  exit 0
}
SETTINGS_JSON="$(printf '%s\n' "$SETTINGS_OUTPUT" | sed -n 's/^ERP_BACKUP_SETTINGS=//p' | tail -n 1)"
if [ -z "$SETTINGS_JSON" ]; then
  warn "نتيجة إعدادات Backup Settings غير مفهومة؛ لا يوجد رفع أو حذف."
  exit 0
fi
SETUP_STATE="$(python3 - "$SETTINGS_JSON" <<'PYSETTINGS'
import json, sys
x = json.loads(sys.argv[1])
if not x.get("enabled"):
    print("disabled")
elif x.get("last_successful_backup"):
    print("already-tested")
else:
    print("initial-test")
PYSETTINGS
)" || {
  warn "تعذر تحليل Backup Settings؛ لا يوجد رفع أو حذف."
  exit 0
}
if [ "$SETUP_STATE" = "disabled" ]; then
  say "النسخ الاحتياطي متوقف من Backup Settings؛ تخطيت النسخة الأولية."
  exit 0
fi

if ! command -v rclone >/dev/null 2>&1; then
  warn "rclone مش موجود. هحاول أثبته من مستودع Ubuntu."
  if sudo apt-get update -y && sudo DEBIAN_FRONTEND=noninteractive apt-get install -y rclone; then :; else
    warn "التثبيت المحلي اكتمل، لكن rclone ما اتثبتش. أعد تشغيل setup-backup.sh بعد حل مشكلة apt."
    exit 0
  fi
fi

umask 077
remote_ready() {
  rclone listremotes 2>/dev/null | grep -Fxq 'gdrive:' && rclone lsd 'gdrive:' >/dev/null 2>&1
}

if ! remote_ready; then
  if ! rclone listremotes 2>/dev/null | grep -Fxq 'gdrive:'; then
    say "في نافذة rclone config، أنشئ remote جديدًا باسم gdrive ونوعه Google Drive (drive). استخدم تسجيل الدخول التلقائي من المتصفح إذا ظهر."
  else
    say "إعداد Google Drive موجود لكنه لم ينجح في اختبار الاتصال؛ افتح rclone config وعدّل remote باسم gdrive."
  fi
  rclone config || true
  [ ! -f "$RCLONE_CONFIG" ] || chmod 600 "$RCLONE_CONFIG"
fi

if ! remote_ready; then
  cat <<'MSG'
تعذر التصريح باستخدام إعداد rclone الحالي. لو ظهر خطأ من Google عند تسجيل الدخول، جرّب إعداد OAuth client مجاني:
1) افتح Google Cloud Console وأنشئ مشروعًا جديدًا.
2) فعّل Google Drive API للمشروع.
3) افتح OAuth consent screen واختر External، ثم ضع حالة النشر Testing وأضف حساب Google الذي سيستخدم Drive كـtest user.
4) من Clients أنشئ OAuth client من نوع Desktop app.
5) ارجع إلى rclone config، عدّل remote المسمى gdrive، واختر advanced config عند سؤال rclone، ثم أدخل Client ID وClient secret من مشروعك. أكمل تسجيل الدخول في المتصفح واحفظ الإعداد.

لا تلصق Client ID أو Client secret في المحادثة أو الريبو. سيحفظهما rclone محليًا فقط في ~/.config/rclone/rclone.conf.
MSG
  read -r -p "بعد ما تكمّل إعداد gdrive في rclone config اضغط Enter للاختبار: " _ || true
  rclone config || true
  [ ! -f "$RCLONE_CONFIG" ] || chmod 600 "$RCLONE_CONFIG"
fi

if ! remote_ready; then
  warn "Google Drive لسه مش متصل. مش هرفع نسخة ولا همسح أي نسخة قديمة. إعداد Backup Settings محفوظ، ويمكن تشغيل الإعداد ده مرة تانية بعد ربط gdrive."
  exit 0
fi

if [ "$SETUP_STATE" = "already-tested" ]; then
  say "سبق تسجيل نسخة ناجحة في Backup Settings؛ مش هكرر النسخة الاختبارية عند إعادة تشغيل المثبت."
  exit 0
fi

say "اتصال Google Drive نجح. هبدأ نسخة اختبار واحدة كاملة وأتحقق من رفعها."
if bash "$RUNNER" "$SITE" "$BENCH_DIR" --force; then
  say "اختبار النسخة انتهى بنجاح."
else
  warn "اختبار النسخة فشل؛ لم يتم تسجيل نجاح أو حذف النسخ القديمة. راجع رسالة الخطأ وشغّل الإعداد مرة ثانية بعد الإصلاح."
fi
exit 0
