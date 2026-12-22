#!/usr/bin/env bash
# نسخة احتياطية محلية كاملة (قاعدة البيانات + الملفات) مع الاحتفاظ بآخر عدد محدد.
# مش محتاج rclone ولا Google Drive ولا أي بيانات اعتماد.
# الاستخدام: erpnext-backup-local <site> <bench-dir> [--force]
set -Eeuo pipefail

SITE="${1:?usage: erpnext-backup-local <site> <bench-dir> [--force]}"
BENCH_DIR="${2:?usage: erpnext-backup-local <site> <bench-dir> [--force]}"
FORCE="${3:-}"

KEEP_DEFAULT=7
INTERVAL_HOURS=12
STATE_DIR="$HOME/.local/state/erpnext-backup"
LOG="$STATE_DIR/$SITE.log"

mkdir -p "$STATE_DIR"
chmod 700 "$STATE_DIR"

log()  { printf '[%s] %s\n' "$(date -Is)" "$*" | tee -a "$LOG"; }
fail() { printf '[%s] [فشل النسخ الاحتياطي] %s\n' "$(date -Is)" "$*" | tee -a "$LOG" >&2; exit 1; }

[[ "$SITE" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || fail "اسم الموقع غير صالح: $SITE"
[[ -d "$BENCH_DIR/sites/$SITE" ]] || fail "الموقع غير موجود: $BENCH_DIR/sites/$SITE"
command -v bench >/dev/null 2>&1 || fail "أمر bench مش موجود في PATH."
command -v python3 >/dev/null 2>&1 || fail "Python 3 مش موجود."

exec 9>"$STATE_DIR/$SITE.lock"
flock -n 9 || fail "فيه نسخة احتياطية شغالة بالفعل للموقع $SITE."

BACKUP_DIR="$BENCH_DIR/sites/$SITE/private/backups"
mkdir -p "$BACKUP_DIR"

# عدد النسخ المحفوظة: من Backup Settings لو متاح، وإلا 7.
KEEP="$KEEP_DEFAULT"
SETTINGS_OUTPUT="$(cd "$BENCH_DIR" && bench --site "$SITE" execute accounting_extras.backup.get_settings 2>/dev/null || true)"
SETTINGS_JSON="$(printf '%s\n' "$SETTINGS_OUTPUT" | sed -n 's/^ERP_BACKUP_SETTINGS=//p' | tail -n 1)"
if [ -n "$SETTINGS_JSON" ]; then
  KEEP="$(python3 - "$SETTINGS_JSON" "$KEEP_DEFAULT" <<'PY'
import json, sys
try:
    value = int(json.loads(sys.argv[1]).get("backup_count") or sys.argv[2])
except Exception:
    value = int(sys.argv[2])
print(value if 1 <= value <= 365 else int(sys.argv[2]))
PY
)"
fi
[[ "$KEEP" =~ ^[0-9]+$ ]] || KEEP="$KEEP_DEFAULT"

# من غير --force: نتخطى لو آخر مجموعة مكتملة أحدث من الفاصل (12 ساعة).
if [ "$FORCE" != "--force" ]; then
  if python3 - "$BACKUP_DIR" "$SITE" "$INTERVAL_HOURS" <<'PY'
import re, sys, time
from pathlib import Path
root, site, hours = Path(sys.argv[1]), sys.argv[2], int(sys.argv[3])
pattern = re.compile(r"^(\d{8}_\d{6})-" + re.escape(site.replace(".", "_")) + r"-database(?:-enc)?\.sql\.gz$")
stamps = [pattern.fullmatch(p.name).group(1) for p in root.iterdir() if p.is_file() and pattern.fullmatch(p.name)]
if not stamps:
    raise SystemExit(1)
newest = max(stamps)
newest_mtime = max(p.stat().st_mtime for p in root.iterdir() if p.is_file() and newest in p.name)
raise SystemExit(0 if (time.time() - newest_mtime) < hours * 3600 else 1)
PY
  then
    log "آخر نسخة أحدث من $INTERVAL_HOURS ساعة؛ مفيش نسخة جديدة دلوقتي."
    exit 0
  fi
fi

START_EPOCH="$(date +%s)"
log "ببدأ نسخة كاملة من $SITE."
cd "$BENCH_DIR"
if ! bench --site "$SITE" backup --with-files >>"$LOG" 2>&1; then
  fail "bench backup فشل. راجع اللوج: $LOG"
fi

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
print(max(candidates)[1])
PY
)" || fail "مش قادر أتعرف على النسخة الجديدة في $BACKUP_DIR."

# لازم المجموعة تبقى كاملة قبل ما نمسح أي حاجة.
python3 - "$BACKUP_DIR" "$SITE" "$PREFIX" <<'PY' || fail "النسخة الجديدة ناقصة (قاعدة البيانات أو الملفات أو إعداد الموقع)."
from pathlib import Path
import sys
root, site, prefix = Path(sys.argv[1]), sys.argv[2], sys.argv[3]
slug = site.replace(".", "_")
names = {p.name for p in root.iterdir() if p.is_file()}
groups = (
    ("database.sql.gz", "database-enc.sql.gz"),
    ("files.tar", "files-enc.tar"),
    ("private-files.tar", "private-files-enc.tar"),
    ("site_config_backup.json", "site_config_backup-enc.json"),
)
missing = [g[0] for g in groups if not any(f"{prefix}-{slug}-{s}" in names for s in g)]
if missing:
    print("missing: " + ", ".join(missing), file=sys.stderr)
    raise SystemExit(1)
PY

log "النسخة $PREFIX اتعملت وكاملة."
python3 - "$BACKUP_DIR" "$SITE" "$PREFIX" <<'PY' | tee -a "$LOG"
from pathlib import Path
import sys
root, site, prefix = Path(sys.argv[1]), sys.argv[2], sys.argv[3]
for p in sorted(root.iterdir()):
    if p.is_file() and p.name.startswith(prefix + "-" + site.replace(".", "_")):
        size = p.stat().st_size
        print(f"  {p.name}  ({size/1024/1024:.1f} MB)")
PY

# الاحتفاظ بآخر $KEEP مجموعة مكتملة فقط.
LOCAL_LIST="$STATE_DIR/$SITE.local-list"
DELETE_LIST="$STATE_DIR/$SITE.delete-list"
python3 - "$BACKUP_DIR" "$LOCAL_LIST" <<'PY' || fail "مش قادر أجهز قايمة النسخ القديمة."
from pathlib import Path
import sys
root, out = Path(sys.argv[1]), Path(sys.argv[2])
out.write_text("".join(p.name + "\n" for p in root.iterdir() if p.is_file()), encoding="utf-8")
PY
if PYTHONPATH="$BENCH_DIR/apps/accounting_extras${PYTHONPATH:+:$PYTHONPATH}" python3 - "$LOCAL_LIST" "$DELETE_LIST" "$SITE" "$KEEP" <<'PY'
from pathlib import Path
import sys
from accounting_extras.backup_logic import old_backup_files
names = Path(sys.argv[1]).read_text(encoding="utf-8").splitlines()
deletes = old_backup_files(names, sys.argv[3], int(sys.argv[4]))
Path(sys.argv[2]).write_text("".join(name + "\n" for name in deletes), encoding="utf-8")
PY
then
  if [ -s "$DELETE_LIST" ]; then
    COUNT="$(wc -l < "$DELETE_LIST" | tr -d ' ')"
    log "بمسح $COUNT ملف من مجموعات أقدم من $KEEP."
    while IFS= read -r name; do
      [ -n "$name" ] || continue
      case "$name" in
        */*|..|.) fail "اسم ملف غير آمن في قايمة الحذف: $name" ;;
      esac
      rm -f -- "$BACKUP_DIR/$name"
    done < "$DELETE_LIST"
  else
    log "مفيش مجموعات أقدم من $KEEP تتشال."
  fi
else
  log "تعذر حساب النسخ القديمة؛ سبت كل النسخ زي ما هي."
fi

log "خلصت النسخة الاحتياطية المحلية لـ $SITE."
