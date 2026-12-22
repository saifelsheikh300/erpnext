#!/usr/bin/env bash
# Install the accounting_extras app on a site (idempotent, safe to re-run).
# Usage: bash customizations/install_accounting_extras.sh <site> [bench-dir]
set -euo pipefail


SITE="${1:?usage: install_accounting_extras.sh <site> [bench-dir]}"
BENCH_DIR="${2:-$HOME/frappe/frappe-bench}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"


say() { printf '\n==> %s\n' "$*"; }
die() { printf '\n[FAILED] %s\n' "$*" >&2; exit 1; }


say "0/4 checks before we touch anything"
[ -d "$BENCH_DIR" ] || die "no bench at $BENCH_DIR. pass the right path: bash customizations/install_accounting_extras.sh $SITE /path/to/frappe-bench"
[ -f "$BENCH_DIR/sites/$SITE/site_config.json" ] || die "site $SITE not found in $BENCH_DIR/sites. check the site name with: ls $BENCH_DIR/sites"
command -v bench >/dev/null 2>&1 || die "the bench command is not in PATH. open a new terminal or run: export PATH=\$HOME/.local/bin:\$PATH"
cd "$BENCH_DIR"
bench --site "$SITE" list-apps | cut -d' ' -f1 | grep -qx erpnext || die "erpnext is not installed on $SITE. run: bench --site $SITE install-app erpnext"
echo "ok: bench=$BENCH_DIR site=$SITE erpnext=installed"


say "1/4 accounting_extras app (cheques and profit distribution)"
if [ ! -d "$BENCH_DIR/apps/accounting_extras" ]; then
  cp -r "$HERE/apps/accounting_extras" "$BENCH_DIR/apps/accounting_extras"; rm -rf "$BENCH_DIR/apps/accounting_extras/.git"; uv pip install -e apps/accounting_extras --python env/bin/python; grep -qx accounting_extras sites/apps.txt || { [ -n "$(tail -c1 sites/apps.txt)" ] && echo >> sites/apps.txt; echo accounting_extras >> sites/apps.txt; }
else
  echo "apps/accounting_extras already there - copying the current files over it"
  cp -r "$HERE/apps/accounting_extras/." "$BENCH_DIR/apps/accounting_extras/"
fi


say "2/4 install the app on the site (runs migrate)"
if ! bench --site "$SITE" list-apps | cut -d' ' -f1 | grep -qx accounting_extras; then
  bench --site "$SITE" install-app accounting_extras
else
  echo "accounting_extras already installed on $SITE - migrating instead"
  bench --site "$SITE" migrate
fi


say "3/4 build assets and clear cache"
bench build --app accounting_extras
bench --site "$SITE" clear-cache


say "4/4 the tests that ship with the app (they roll themselves back)"
bench --site "$SITE" run-tests --app accounting_extras || echo "warn: the tests did not pass — read the output above before you use the app"

cat <<'MSG'

  done. next steps, in the browser:

  1) افتح /app/accounting-extras-settings واعمل صف للشركة
     حط: الحساب البنكي للتحصيل، الحساب البنكي للشيكات الصادرة،
     حساب مصروف رسوم الارتجاع، حساب الأرباح المحتجزة، وحساب حقوق الملكية الافتراضي
  2) /app/partner — اعمل الشركاء بنسبهم وحساباتهم (المجموع 100%)
  3) /app/cheque — سجّل شيك وارد أو صادر، وارفع الفواتير اللي بيتسددها
  4) من زرار «إجراءات الشيك»: تحت التحصيل / تحصيل / مرتجع
  5) التقارير: /app/query-report/Cheques Due Soon وCheque Balances وPartner Equity

  كل خطوة بتتسجل في /app/cheque-log، والحسابات بتتراجع قبل أي ترحيل.

MSG
