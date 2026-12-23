#!/usr/bin/env bash
# restore-backup.sh — يرجّع نسخة احتياطية على جهاز جديد (أو على نفس الجهاز).
#
# الاستخدام:
#   curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext/main/restore-backup.sh | bash
#   أو لو الملفات في مجلد معيّن:
#   curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext/main/restore-backup.sh | bash -s -- /path/to/backups
#
# بيدوّر على أحدث ملف `*-database.sql.gz` في: المجلد اللي انت باصي له، أو ~/backups، أو
# sites جوه الـbench، أو المجلد الحالي. وبياخد معاه ملفات المرفقات لو موجودة.
# بيعمل نسخة احتياطية من الوضع الحالي قبل ما يرجّع، وبيقدر يتشغّل أكتر من مرة.

set -uo pipefail

ok()   { printf '\033[32m[OK]\033[0m %s\n' "$*"; }
warn() { printf '\033[33m[!]\033[0m %s\n' "$*"; }
die()  { printf '\033[31m[✖]\033[0m %s\n' "$*" >&2; exit 1; }

# ------------------------------------------------------------------ المستخدم
if [ "$(id -u)" -eq 0 ]; then
  if [ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != "root" ]; then
    RUN_USER="$SUDO_USER"
  else
    die "شغّل السكربت من حساب المستخدم العادي (اللي عليه bench)، مش من root."
  fi
else
  RUN_USER="$(id -un)"
fi
RUN_HOME="$(getent passwd "$RUN_USER" | cut -d: -f6)"
[ -n "${RUN_HOME:-}" ] || RUN_HOME="$HOME"

# ------------------------------------------------------------------ bench dir
BENCH_DIR="$RUN_HOME/frappe/frappe-bench"
if [ ! -d "$BENCH_DIR/apps" ]; then
  for _cand in /frappe/frappe-bench /home/*/frappe/frappe-bench "$RUN_HOME/frappe-bench"; do
    if [ -d "$_cand/apps" ] && [ -d "$_cand/sites" ]; then
      BENCH_DIR="$_cand"
      break
    fi
  done
  unset _cand
fi
[ -d "$BENCH_DIR/sites" ] || die "مش لاقي مجلد bench. دوّرت في: $RUN_HOME/frappe/frappe-bench و /frappe/frappe-bench و /home/*/frappe/frappe-bench. لو الـbench في مكان تاني، قولّي المسار."

# ------------------------------------------------------------------ مكان النسخة
SEARCH_DIRS=()
[ -n "${1:-}" ] && SEARCH_DIRS+=("$1")
SEARCH_DIRS+=("$RUN_HOME/backups" "$BENCH_DIR/sites" "$PWD")

DB_FILE=""
for d in "${SEARCH_DIRS[@]}"; do
  [ -d "$d" ] || continue
  _found="$(find "$d" -maxdepth 4 -type f -name '*-database.sql.gz' -printf '%T@ %p\n' 2>/dev/null | sort -rn | head -1 | cut -d' ' -f2-)"
  if [ -n "$_found" ]; then
    DB_FILE="$_found"
    break
  fi
done
unset _found
[ -n "$DB_FILE" ] || die "مش لاقي أي ملف نسخة احتياطية (*-database.sql.gz). حط الملفات في مجلد اسمه backups في home بتاعك: $RUN_HOME/backups"

BACKUP_DIR="$(cd "$(dirname "$DB_FILE")" && pwd)"
BASE="$(basename "$DB_FILE")"
STEM="${BASE%-database.sql.gz}"

# ------------------------------------------------------------------ اسم الموقع
# الشكل الحقيقي من bench: 20261223_104500-site1_local-database.sql.gz
# (التاريخ الأول، واسم الموقع بالنقطة بيتحول شرطة سفلية). وبنقبل برضه الشكل
# site1.local-20261223-104500-database.sql.gz لو حد سمّى الملف كده بإيده.
TS=""
SITE_RAW=""
if printf '%s' "$STEM" | grep -Eq '^[0-9]{8}_[0-9]{6}-.+$'; then
  TS="${STEM:0:15}"
  SITE_RAW="${STEM:16}"
elif printf '%s' "$STEM" | grep -Eq '^.+[_-][0-9]{8}[_-][0-9]{6}$'; then
  TS="$(printf '%s' "$STEM" | grep -Eo '[0-9]{8}[_-][0-9]{6}$')"
  SITE_RAW="${STEM%-$TS}"
else
  SITE_RAW="${STEM%%-*}"
fi
[ -n "$SITE_RAW" ] || die "مش عارف أطلع اسم الموقع من اسم الملف: $BASE"

# اسم الموقع جوه الأوامر بنقطة (site1.local)، وفي اسم الملف بشرطة سفلية (site1_local)
SITE=""
for cand in "$SITE_RAW" "$(printf '%s' "$SITE_RAW" | tr '_' '.')"; do
  if [ -f "$BENCH_DIR/sites/$cand/site_config.json" ]; then
    SITE="$cand"
    break
  fi
done
[ -n "$SITE" ] || SITE="$(printf '%s' "$SITE_RAW" | tr '_' '.')"

# ------------------------------------------------------------------ المرفقات
find_attach() { # $1 = النمط  $2 = كلمة مستبعدة (اختياري)
  local hit="" excl="${2:-}"
  if [ -n "$TS" ]; then
    if [ -n "$excl" ]; then
      hit="$(find "$BACKUP_DIR" -maxdepth 1 -type f -name "$TS-*$1*" ! -name "*$excl*" 2>/dev/null | sort | tail -1)"
    else
      hit="$(find "$BACKUP_DIR" -maxdepth 1 -type f -name "$TS-*$1*" 2>/dev/null | sort | tail -1)"
    fi
  fi
  if [ -z "$hit" ]; then
    if [ -n "$excl" ]; then
      hit="$(find "$BACKUP_DIR" -maxdepth 1 -type f -name "*$SITE_RAW*$1*" ! -name "*$excl*" 2>/dev/null | sort | tail -1)"
    else
      hit="$(find "$BACKUP_DIR" -maxdepth 1 -type f -name "*$SITE_RAW*$1*" 2>/dev/null | sort | tail -1)"
    fi
  fi
  printf '%s' "$hit"
}
# private-files.tar بيطابق نمط files.tar برضه، فبنستبعده لما بندور على العام
FILES_TAR="$(find_attach '-files.tar' 'private')"
PRIV_TAR="$(find_attach '-private-files.tar')"

printf '\n== استرجاع نسخة احتياطية ==\n'
printf 'مجلد bench: %s\n' "$BENCH_DIR"
printf 'الملف: %s\n' "$DB_FILE"
printf 'الموقع: %s\n' "$SITE"
if [ -n "$FILES_TAR" ]; then ok "مرفقات عامة: $(basename "$FILES_TAR")"; else warn "مفيش ملف مرفقات عامة (files.tar) — هكمّل بالداتابيز بس، يعني الصور والمرفقات القديمة مش هترجع."; fi
if [ -n "$PRIV_TAR" ]; then ok "مرفقات خاصة: $(basename "$PRIV_TAR")"; else warn "مفيش ملف مرفقات خاصة (private-files.tar) — هكمّل من غيره."; fi
printf '\n'

# ------------------------------------------------------------------ الموقع موجود؟
if [ ! -f "$BENCH_DIR/sites/$SITE/site_config.json" ]; then
  die "الموقع $SITE مش موجود على الجهاز ده. اعمل الأول: cd $BENCH_DIR && bench new-site $SITE  وبعدها شغّلني تاني."
fi

cd "$BENCH_DIR" || die "مش قادر أدخل مجلد bench: $BENCH_DIR"

# ------------------------------------------------------------------ احتياطي من الاحتياطي
printf 'بعمل نسخة من الوضع الحالي قبل الاسترجاع...\n'
if bench --site "$SITE" backup --with-files </dev/null; then
  SAFETY="$(find "$BENCH_DIR/sites/$SITE/private/backups" -maxdepth 1 -type f -name '*-database.sql.gz' -printf '%T@ %p\n' 2>/dev/null | sort -rn | head -1 | cut -d' ' -f2-)"
  ok "النسخة الأمان اتعملت: ${SAFETY:-غير معروف}"
else
  warn "مقدرتش أعمل نسخة أمان من الوضع الحالي؛ هكمّل على مسؤوليتك."
fi

# ------------------------------------------------------------------ الاسترجاع
RESTORE_ARGS=(--site "$SITE" restore "$DB_FILE" --force)
[ -n "$FILES_TAR" ] && RESTORE_ARGS+=(--with-public-files "$FILES_TAR")
[ -n "$PRIV_TAR" ] && RESTORE_ARGS+=(--with-private-files "$PRIV_TAR")

printf '\nبرجّع الداتابيز...\n'
if ! bench "${RESTORE_ARGS[@]}" </dev/null; then
  die "الاسترجاع فشل. اتأكد إن الملف مش تالف (جرّب: gzip -t \"$DB_FILE\") وإن MariaDB شغالة (sudo systemctl status mariadb)."
fi
ok "الداتابيز اترجعت"

printf '\nبشتغل migrate...\n'
bench --site "$SITE" migrate </dev/null || warn "migrate رجع بخطأ — الموقع ممكن يشتغل برضه، بس راجع اللوج."

bench --site "$SITE" clear-cache </dev/null || warn "clear-cache رجع بخطأ."

printf '\nبعيد تشغيل الخدمات...\n'
if ! bench restart </dev/null 2>/dev/null; then
  sudo systemctl restart erpnext-redis erpnext erpnext-worker erpnext-scheduler 2>/dev/null \
    || sudo systemctl restart erpnext 2>/dev/null \
    || warn "مقدرتش أعيد تشغيل الخدمة — شغّل: sudo systemctl restart erpnext"
fi
ok "الخدمات اتعملها إعادة تشغيل"

# ------------------------------------------------------------------ التأكيد
count_rows() { # $1 = اسم الـdoctype
  bench --site "$SITE" execute frappe.db.count --args "[\"$1\"]" </dev/null 2>/dev/null | tr -dc '0-9'
}
ITEMS="$(count_rows Item)"
CUSTOMERS="$(count_rows Customer)"

printf '\n== الملخص ==\n'
printf 'الموقع: %s\n' "$SITE"
printf 'الأصناف (Item): %s\n' "${ITEMS:-مش معروف}"
printf 'العملاء (Customer): %s\n' "${CUSTOMERS:-مش معروف}"
for unit in erpnext-redis erpnext erpnext-worker erpnext-scheduler; do
  if systemctl is-active --quiet "$unit" 2>/dev/null; then ok "$unit شغالة"; else warn "$unit مش شغالة"; fi
done

if [ -z "${ITEMS:-}${CUSTOMERS:-}" ]; then
  warn "مش قادر أقرا عدد السجلات. اتأكد بنفسك من الموقع: http://localhost:8000"
fi

printf '\nافتح http://localhost:8000 واعمل refresh (Ctrl+Shift+R).\n'
