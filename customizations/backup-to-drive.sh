#!/usr/bin/env bash
# Take one Frappe backup, upload only that generation, verify it, then prune old generations.
set -Eeuo pipefail

SITE="${1:?usage: erpnext-backup-to-drive <site> <bench-dir> [--force]}"
BENCH_DIR="${2:?usage: erpnext-backup-to-drive <site> <bench-dir> [--force]}"
FORCE="${3:-}"
REMOTE="gdrive"
export RCLONE_CONFIG="$HOME/.config/rclone/rclone.conf"

fail() { printf '[فشل النسخ الاحتياطي] %s\n' "$*" >&2; exit 1; }
info() { printf '[النسخ الاحتياطي] %s\n' "$*"; }

[[ "$SITE" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || fail "اسم الموقع غير صالح: $SITE"
[[ -d "$BENCH_DIR/sites/$SITE" ]] || fail "الموقع غير موجود: $BENCH_DIR/sites/$SITE"
command -v bench >/dev/null 2>&1 || fail "أمر bench مش موجود في PATH."
command -v rclone >/dev/null 2>&1 || fail "rclone مش متثبت."
command -v python3 >/dev/null 2>&1 || fail "Python 3 مش موجود."

STATE_DIR="$HOME/.local/state/erpnext-backup"
mkdir -p "$STATE_DIR"
chmod 700 "$STATE_DIR"
exec 9>"$STATE_DIR/$SITE.lock"
flock -n 9 || fail "فيه نسخة احتياطية شغالة بالفعل للموقع $SITE."

cd "$BENCH_DIR"
settings_output="$(bench --site "$SITE" execute accounting_extras.backup.get_settings 2>&1)" || {
  printf '%s\n' "$settings_output" >&2
  fail "تعذر قراءة Backup Settings من ERPNext."
}
settings_json="$(printf '%s\n' "$settings_output" | sed -n 's/^ERP_BACKUP_SETTINGS=//p' | tail -n 1)"
[ -n "$settings_json" ] || { printf '%s\n' "$settings_output" >&2; fail "نتيجة إعدادات النسخ الاحتياطي غير مفهومة."; }
mapfile -d '' settings < <(python3 - "$settings_json" <<'PY'
import json, sys
x = json.loads(sys.argv[1])
folder = str(x.get("drive_folder") or "").strip().strip("/")
if not folder or any(part in (".", "..") for part in folder.split("/")):
    raise SystemExit("invalid Drive folder")
values = [x.get("enabled", 0), x.get("backup_time"), x.get("interval_hours"), x.get("backup_count"), folder, x.get("last_successful_backup") or ""]
for value in values:
    sys.stdout.buffer.write(str(value).encode("utf-8") + b"\0")
PY
) || fail "قيمة مجلد Google Drive غير صالحة أو الإعدادات ناقصة."
[ "${#settings[@]}" -eq 6 ] || fail "إعدادات النسخ الاحتياطي ناقصة."
ENABLED="${settings[0]}"
BACKUP_TIME="${settings[1]}"
INTERVAL_HOURS="${settings[2]}"
KEEP_COUNT="${settings[3]}"
DRIVE_FOLDER="${settings[4]}"
LAST_SUCCESS="${settings[5]}"

if [ "$ENABLED" != "1" ] && [ "$ENABLED" != "True" ] && [ "$ENABLED" != "true" ]; then
  info "النسخ الاحتياطي متوقف من إعدادات ERPNext؛ لم يتم إنشاء أو رفع نسخة."
  exit 0
fi
[[ "$INTERVAL_HOURS" =~ ^[0-9]+$ ]] && [ "$INTERVAL_HOURS" -ge 1 ] && [ "$INTERVAL_HOURS" -le 168 ] || fail "الفاصل بالساعات لازم يكون من 1 إلى 168."
[[ "$KEEP_COUNT" =~ ^[0-9]+$ ]] && [ "$KEEP_COUNT" -ge 1 ] && [ "$KEEP_COUNT" -le 365 ] || fail "عدد النسخ المحتفظ بها لازم يكون من 1 إلى 365."

rclone listremotes | grep -Fxq "$REMOTE:" || fail "إعداد rclone باسم $REMOTE غير موجود. شغّل إعداد النسخ الاحتياطي من المثبت."
SITE_SLUG="${SITE//./_}"
BACKUP_DIR="$BENCH_DIR/sites/$SITE/private/backups"
mkdir -p "$BACKUP_DIR"
START_EPOCH="$(date +%s)"
info "ببدأ نسخة كاملة من $SITE."
bench --site "$SITE" backup --with-files

PREFIX="$(python3 - "$BACKUP_DIR" "$SITE" "$START_EPOCH" <<'PY'
from pathlib import Path
import re, sys
root, site, started = Path(sys.argv[1]), sys.argv[2], int(sys.argv[3])
site_slug = site.replace(".", "_")
pattern = re.compile(r"^(\d{8}_\d{6})-" + re.escape(site_slug) + r"-database(?:-enc)?\.sql\.gz$")
candidates = []
for path in root.iterdir():
    match = pattern.fullmatch(path.name)
    if match and path.is_file() and path.stat().st_mtime >= started - 5:
        candidates.append((path.stat().st_mtime_ns, match.group(1)))
if not candidates:
    raise SystemExit("Could not identify a new database backup from this run")
prefix = max(candidates)[1]
suffix_groups = (
    ("database.sql.gz", "database-enc.sql.gz"),
    ("files.tar", "files-enc.tar"),
    ("private-files.tar", "private-files-enc.tar"),
    ("site_config_backup.json", "site_config_backup-enc.json"),
)
files = {p.name for p in root.iterdir() if p.is_file()}
missing = ["one of " + "/".join(group) for group in suffix_groups if not any(f"{prefix}-{site_slug}-{suffix}" in files for suffix in group)]
if missing:
    raise SystemExit("Full backup is incomplete; missing: " + ", ".join(missing))
print(prefix)
PY
)" || fail "النسخة الجديدة ناقصة. محتاج قاعدة البيانات والملفات العامة والخاصة وملف إعداد الموقع قبل الرفع."

DEST="$REMOTE:$DRIVE_FOLDER/$SITE"
FILTER="$PREFIX-$SITE_SLUG-*"
info "برفع ملفات النسخة $PREFIX إلى Google Drive."
rclone copy "$BACKUP_DIR" "$DEST" --include "$FILTER"
info "بتحقق من وجود ملفات النسخة الجديدة على Google Drive."
rclone check "$BACKUP_DIR" "$DEST" --one-way --include "$FILTER"

# This is the first point at which the app records a successful backup.
SUCCESS_OUTPUT="$(bench --site "$SITE" execute accounting_extras.backup.record_success 2>&1)" || {
  printf '%s\n' "$SUCCESS_OUTPUT" >&2
  fail "الرفع اتأكد، لكن تعذر تسجيل وقت النجاح في ERPNext."
}
printf '%s\n' "$SUCCESS_OUTPUT"

# Prune only complete, recognized generations for this site, after upload verification.
# The rclone file list is parsed as data and constrained to Bench's known filename forms.
REMOTE_LIST="$STATE_DIR/$SITE.remote-list"
DELETE_LIST="$STATE_DIR/$SITE.delete-list"
REMAINING_LIST="$STATE_DIR/$SITE.remaining-list"
rclone lsf --files-only "$DEST" > "$REMOTE_LIST"
PYTHONPATH="$BENCH_DIR/apps/accounting_extras${PYTHONPATH:+:$PYTHONPATH}" python3 - "$REMOTE_LIST" "$DELETE_LIST" "$SITE" "$KEEP_COUNT" <<'PY'
from pathlib import Path
import sys
from accounting_extras.backup_logic import old_backup_files
names = Path(sys.argv[1]).read_text(encoding="utf-8").splitlines()
deletes = old_backup_files(names, sys.argv[3], int(sys.argv[4]))
Path(sys.argv[2]).write_text("".join(name + "\n" for name in deletes), encoding="utf-8")
PY
if [ -s "$DELETE_LIST" ]; then
  delete_count="$(wc -l < "$DELETE_LIST" | tr -d ' ' )"
  info "النسخة الجديدة مؤكدة. بمسح $delete_count ملفًا من مجموعات النسخ الأقدم من العدد المحدد ($KEEP_COUNT)."
  if rclone delete "$DEST" --files-from-raw "$DELETE_LIST"; then
    if rclone lsf --files-only "$DEST" > "$REMAINING_LIST" && python3 - "$DELETE_LIST" "$REMAINING_LIST" <<'PY'
from pathlib import Path
import sys
expected = set(Path(sys.argv[1]).read_text(encoding="utf-8").splitlines())
remaining = set(Path(sys.argv[2]).read_text(encoding="utf-8").splitlines())
raise SystemExit(1 if expected & remaining else 0)
PY
    then
      info "تم التحقق من حذف ملفات النسخ الأقدم فقط."
    else
      info "الرفع ناجح، لكن لم أقدر أتحقق من اكتمال حذف النسخ الأقدم؛ هتفضل النسخة الجديدة محفوظة."
    fi
  else
    info "الرفع ناجح ومؤكد، لكن حذف النسخ الأقدم فشل. النسخة الجديدة محفوظة، وهيتكرر التنظيف بعد نسخة قادمة."
  fi
else
  info "مفيش مجموعات نسخ قديمة مكتملة تتجاوز العدد المطلوب ($KEEP_COUNT)."
fi
info "اكتمل النسخ والرفع والتحقق، وتم تحديث وقت آخر نجاح في ERPNext."
