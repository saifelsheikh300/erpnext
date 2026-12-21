#!/usr/bin/env bash
# Install the easyorders_bridge app on a site (idempotent, safe to re-run).
# Usage: bash customizations/install_easyorders_bridge.sh <site> [bench-dir]
set -euo pipefail


SITE="${1:?usage: install_easyorders_bridge.sh <site> [bench-dir]}"
BENCH_DIR="${2:-$HOME/frappe/frappe-bench}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"


say() { printf '\n==> %s\n' "$*"; }
die() { printf '\n[FAILED] %s\n' "$*" >&2; exit 1; }


say "0/4 checks before we touch anything"
[ -d "$BENCH_DIR" ] || die "no bench at $BENCH_DIR. pass the right path: bash customizations/install_easyorders_bridge.sh $SITE /path/to/frappe-bench"
[ -f "$BENCH_DIR/sites/$SITE/site_config.json" ] || die "site $SITE not found in $BENCH_DIR/sites. check the site name with: ls $BENCH_DIR/sites"
command -v bench >/dev/null 2>&1 || die "the bench command is not in PATH. open a new terminal or run: export PATH=\$HOME/.local/bin:\$PATH"
cd "$BENCH_DIR"
bench --site "$SITE" list-apps | cut -d' ' -f1 | grep -qx erpnext || die "erpnext is not installed on $SITE. run: bench --site $SITE install-app erpnext"
echo "ok: bench=$BENCH_DIR site=$SITE erpnext=installed"


say "1/4 easyorders_bridge app (orders in, stock out)"
if [ ! -d "$BENCH_DIR/apps/easyorders_bridge" ]; then
  cp -r "$HERE/apps/easyorders_bridge" "$BENCH_DIR/apps/easyorders_bridge"; rm -rf "$BENCH_DIR/apps/easyorders_bridge/.git"; uv pip install -e apps/easyorders_bridge --python env/bin/python; grep -qx easyorders_bridge sites/apps.txt || { [ -n "$(tail -c1 sites/apps.txt)" ] && echo >> sites/apps.txt; echo easyorders_bridge >> sites/apps.txt; }
else
  echo "apps/easyorders_bridge already there - copying the current files over it"
  cp -r "$HERE/apps/easyorders_bridge/." "$BENCH_DIR/apps/easyorders_bridge/"
fi


say "2/4 install the app on the site (runs migrate)"
if ! bench --site "$SITE" list-apps | cut -d' ' -f1 | grep -qx easyorders_bridge; then
  bench --site "$SITE" install-app easyorders_bridge
else
  echo "easyorders_bridge already installed on $SITE - migrating instead"
  bench --site "$SITE" migrate
fi


say "3/4 build assets and clear cache"
bench build --app easyorders_bridge
bench --site "$SITE" clear-cache


say "4/4 make sure the scheduler is on (the stock push runs from it)"
bench --site "$SITE" enable-scheduler

cat <<'MSG'

  done. next steps, in the browser:

  1) افتح  /app/easyorders-settings
  2) حط client id و client secret من بوابة EasyOrders، والـ Redirect URI زي ما هو مسجل عندهم
  3) اضغط «اربط EasyOrders» ووافق من حساب المتجر
  4) اختار الشركة والمخزن والعملة ونوع المستند (Sales Order أو Sales Invoice)
     وحساب الدفع عند الاستلام وحساب الشحن
  5) علّم «مفعّل» واحفظ — الـ Webhook URL هيظهر في الصفحة، حطه في بوابة EasyOrders
     مع الـ topics: orders/created و orders/updated

  كل نداء بيتسجل في /app/easyorders-log — ابص هناك لو حاجة مشيت غلط.

MSG
