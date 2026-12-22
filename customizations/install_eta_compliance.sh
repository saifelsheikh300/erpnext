#!/usr/bin/env bash
# Install the eta_compliance app on a site (idempotent, safe to re-run).
# Usage: bash customizations/install_eta_compliance.sh <site> [bench-dir]
set -euo pipefail


SITE="${1:?usage: install_eta_compliance.sh <site> [bench-dir]}"
BENCH_DIR="${2:-$HOME/frappe/frappe-bench}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"


say() { printf '\n==> %s\n' "$*"; }
die() { printf '\n[FAILED] %s\n' "$*" >&2; exit 1; }


say "0/4 checks before we touch anything"
[ -d "$BENCH_DIR" ] || die "no bench at $BENCH_DIR. pass the right path: bash customizations/install_eta_compliance.sh $SITE /path/to/frappe-bench"
[ -f "$BENCH_DIR/sites/$SITE/site_config.json" ] || die "site $SITE not found in $BENCH_DIR/sites. check the site name with: ls $BENCH_DIR/sites"
command -v bench >/dev/null 2>&1 || die "the bench command is not in PATH. open a new terminal or run: export PATH=\$HOME/.local/bin:\$PATH"
cd "$BENCH_DIR"
bench --site "$SITE" list-apps | cut -d' ' -f1 | grep -qx erpnext || die "erpnext is not installed on $SITE. run: bench --site $SITE install-app erpnext"
echo "ok: bench=$BENCH_DIR site=$SITE erpnext=installed"


say "1/4 eta_compliance app (ETA e-invoice)"
if [ ! -d "$BENCH_DIR/apps/eta_compliance" ]; then
  cp -r "$HERE/apps/eta_compliance" "$BENCH_DIR/apps/eta_compliance"; rm -rf "$BENCH_DIR/apps/eta_compliance/.git"; uv pip install -e apps/eta_compliance --python env/bin/python; grep -qx eta_compliance sites/apps.txt || { [ -n "$(tail -c1 sites/apps.txt)" ] && echo >> sites/apps.txt; echo eta_compliance >> sites/apps.txt; }
else
  echo "apps/eta_compliance already there - copying the current files over it"
  cp -r "$HERE/apps/eta_compliance/." "$BENCH_DIR/apps/eta_compliance/"
fi


say "2/4 install the app on the site (runs migrate, creates the doctypes and the custom fields)"
if ! bench --site "$SITE" list-apps | cut -d' ' -f1 | grep -qx eta_compliance; then
  bench --site "$SITE" install-app --force eta_compliance
else
  echo "eta_compliance already installed on $SITE - migrating instead"
  bench --site "$SITE" migrate
fi


say "3/4 build assets and clear cache"
bench build --app eta_compliance
bench --site "$SITE" clear-cache


say "4/4 make sure the scheduler is on (the status follow-up runs from it)"
bench --site "$SITE" enable-scheduler

cat <<'MSG'

  done. next steps, in the browser:

  1) افتح  /app/eta-settings
  2) اختار البيئة (Sandbox الأول)، وسيب عنواني الـ Identity والـ API زي ما هما
  3) حط الـ Client ID والـ Client Secret من بوابة ETA، واضغط «اختبر الاتصال»
  4) حط الشركة والـ Activity Code والـ Branch ID
  5) ارفع شهادة التوقيع (.p12/.pfx) وكلمة سرها
  6) ظبّط خريطة الضرائب: كل حساب ضريبة في ERPNext قصاده كود ETA (T1 = ق.م.أ)
  7) علّم «مفعّل» واحفظ

  الفاتورة بعد كده فيها زرار «إرسال للفاتورة الإلكترونية»، وكل محاولة بتتسجل
  في /app/eta-submission-log.

MSG
