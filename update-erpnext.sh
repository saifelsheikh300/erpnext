#!/usr/bin/env bash
# update-erpnext.sh — تحديث آمن لـ ERPNext: نسخة احتياطية إجبارية → تحديث → فحص → استرجاع تلقائي لو فشل.
# آمن لو اتشغل أكتر من مرة.
set -uo pipefail

BENCH_DIR="${BENCH_DIR:-$HOME/frappe/frappe-bench}"
SITE="${SITE:-site1.local}"
SERVICES="erpnext erpnext-redis erpnext-worker erpnext-scheduler"

say()  { printf '\n==> %s\n' "$*"; }
ok()   { printf '  \u2714 %s\n' "$*"; }
warn() { printf '  \u26a0 %s\n' "$*"; }
bad()  { printf '  \u2716 %s\n' "$*"; }

[ -d "$BENCH_DIR" ] || { bad "مجلد bench مش موجود: $BENCH_DIR — شغّل المثبت الأول."; exit 1; }
cd "$BENCH_DIR" || exit 1

say "1) نسخة احتياطية إجبارية"
BK_LOG=/tmp/erpnext-update-backup.log
if bench --site "$SITE" backup --with-files > "$BK_LOG" 2>&1; then
  BK_DIR="$BENCH_DIR/sites/$SITE/private/backups"
  ok "النسخة اتعملت: $BK_DIR"
  ls -1t "$BK_DIR" 2>/dev/null | head -4 | sed 's/^/    /'
else
  tail -20 "$BK_LOG"
  bad "فشلت النسخة الاحتياطية — مش هكمل تحديث من غيرها."
  exit 1
fi

restore_latest() {
  local db pub priv
  db=$(ls -1t "$BK_DIR"/*-database.sql.gz 2>/dev/null | head -1)
  pub=$(ls -1t "$BK_DIR"/*-files.tar 2>/dev/null | head -1)
  priv=$(ls -1t "$BK_DIR"/*-private-files.tar 2>/dev/null | head -1)
  [ -n "${db:-}" ] || { bad "مفيش ملف نسخة احتياطية للاسترجاع."; return 1; }
  say "استرجاع النسخة الاحتياطية"
  local args=(--force)
  [ -n "${pub:-}" ] && args+=(--with-public-files "$pub")
  [ -n "${priv:-}" ] && args+=(--with-private-files "$priv")
  if bench --site "$SITE" restore "$db" "${args[@]}"; then
    bench --site "$SITE" migrate >/dev/null 2>&1
    bench --site "$SITE" clear-cache >/dev/null 2>&1
    ok "السايت رجع للنسخة الاحتياطية"
    return 0
  fi
  bad "الاسترجاع نفسه فشل — النسخة موجودة هنا: $BK_DIR"
  return 1
}

restart_services() {
  for s in $SERVICES; do
    sudo -n systemctl restart "$s" >/dev/null 2>&1 || systemctl restart "$s" >/dev/null 2>&1 || true
  done
  sleep 5
}

post_checks() {
  local fails=0 code apps
  say "فحص بعد التحديث"
  for s in $SERVICES; do
    if systemctl is-active --quiet "$s" 2>/dev/null; then ok "الخدمة $s شغالة"; else bad "الخدمة $s واقفة"; fails=1; fi
  done
  code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 20 http://localhost:8000 2>/dev/null || echo 000)
  if [ "$code" = "200" ]; then ok "المنفذ 8000 بيرد 200"; else bad "المنفذ 8000 بيرد $code"; fails=1; fi
  apps=$(bench --site "$SITE" list-apps 2>/dev/null | awk '{print $1}')
  if [ -n "$apps" ]; then
    ok "التطبيقات: $(printf '%s' "$apps" | tr '\n' ' ')"
    printf '%s\n' "$apps" | grep -qx erpnext || { bad "erpnext مش في قائمة التطبيقات"; fails=1; }
  else
    bad "مش قادر أقرا قائمة التطبيقات"
    fails=1
  fi
  return "$fails"
}

say "2) تحديث (bench update)"
if ! bench update > /tmp/erpnext-update.log 2>&1; then
  tail -30 /tmp/erpnext-update.log
  bad "التحديث فشل."
  restart_services
  if restore_latest; then
    restart_services
    echo
    echo "  ⚠ التحديث فشل — رجّعت السايت للنسخة الاحتياطية. السايت زي ما كان قبل التحديث."
  else
    echo "  ✖ التحديث فشل والاسترجاع كمان فشل. النسخة الاحتياطية هنا: $BK_DIR"
  fi
  exit 1
fi
ok "bench update خلص"

say "3) migrate + build + restart"
if ! bench --site "$SITE" migrate > /tmp/erpnext-migrate.log 2>&1; then
  tail -30 /tmp/erpnext-migrate.log
  bad "migrate فشل."
  restart_services
  if restore_latest; then
    restart_services
    echo
    echo "  ⚠ التحديث فشل عند migrate — رجّعت السايت للنسخة الاحتياطية."
  fi
  exit 1
fi
ok "migrate خلص"
bench build > /tmp/erpnext-build.log 2>&1 || warn "bench build رجّع خطأ (شوف /tmp/erpnext-build.log)"
restart_services

if post_checks; then
  echo
  say "خلصنا"
  echo "  التحديث نجح. النسخة الاحتياطية محفوظة في: $BK_DIR"
  exit 0
fi

bad "الفحص بعد التحديث فشل."
if restore_latest; then
  restart_services
  echo
  echo "  ⚠ رجّعت السايت للنسخة الاحتياطية. لو لسه فيه مشكلة: bash ~/doctor.sh"
else
  echo "  ✖ الاسترجاع فشل. النسخة الاحتياطية هنا: $BK_DIR"
fi
exit 1
