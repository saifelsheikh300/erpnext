#!/usr/bin/env bash
# Install the shipping_custody app on a site (idempotent, safe to re-run).
# Usage: bash customizations/install_shipping_custody.sh <site> [bench-dir]
set -euo pipefail


SITE="${1:?usage: install_shipping_custody.sh <site> [bench-dir]}"
BENCH_DIR="${2:-$HOME/frappe/frappe-bench}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"


say() { printf '\n==> %s\n' "$*"; }
die() { printf '\n[FAILED] %s\n' "$*" >&2; exit 1; }


say "0/4 checks before we touch anything"
[ -d "$BENCH_DIR" ] || die "no bench at $BENCH_DIR. pass the right path: bash customizations/install_shipping_custody.sh $SITE /path/to/frappe-bench"
[ -f "$BENCH_DIR/sites/$SITE/site_config.json" ] || die "site $SITE not found in $BENCH_DIR/sites. check the site name with: ls $BENCH_DIR/sites"
command -v bench >/dev/null 2>&1 || die "the bench command is not in PATH. open a new terminal or run: export PATH=\$HOME/.local/bin:\$PATH"
cd "$BENCH_DIR"
bench --site "$SITE" list-apps | cut -d' ' -f1 | grep -qx erpnext || die "erpnext is not installed on $SITE. run: bench --site $SITE install-app erpnext"
echo "ok: bench=$BENCH_DIR site=$SITE erpnext=installed"


say "1/4 shipping_custody app (shipping companies + rep custody)"
if [ ! -d "$BENCH_DIR/apps/shipping_custody" ]; then
  cp -r "$HERE/apps/shipping_custody" "$BENCH_DIR/apps/shipping_custody"; rm -rf "$BENCH_DIR/apps/shipping_custody/.git"; uv pip install -e apps/shipping_custody --python env/bin/python; grep -qx shipping_custody sites/apps.txt || { [ -n "$(tail -c1 sites/apps.txt)" ] && echo >> sites/apps.txt; echo shipping_custody >> sites/apps.txt; }
else
  echo "apps/shipping_custody already there - copying the current files over it"
  cp -r "$HERE/apps/shipping_custody/." "$BENCH_DIR/apps/shipping_custody/"
fi


say "2/4 install the app on the site (runs migrate)"
if ! bench --site "$SITE" list-apps | cut -d' ' -f1 | grep -qx shipping_custody; then
  bench --site "$SITE" install-app shipping_custody
else
  echo "shipping_custody already installed on $SITE - migrating instead"
  bench --site "$SITE" migrate
fi


say "3/4 build assets and clear cache"
bench build --app shipping_custody
bench --site "$SITE" clear-cache


say "4/4 done - what to do in the browser"
cat <<'MSG'

  1) افتح  /app/shipping-settings
     - الشركة
     - حساب مصروف الشحن، وحساب عجز العهدة، ومركز التكلفة
     - الحساب اللي بيتدفع منه (بنك أو نقدية)

  2) /app/shipping-company — اعمل شركة شحن لكل شركة بتتعامل معاها
     - لازم تربطها بمورد (Supplier)، عشان المصروف والسداد يتسجلوا عليها

  3) /app/shipment — الشحنة بترتبط بفاتورة بيع أو إذن تسليم، والتكلفة بتتحسب لوحدها
     - زر «تم التسليم» و«مرتجع» بيغيروا الحالة بعد الترحيل

  4) /app/shipping-settlement — التسوية الشهرية
     - اختار الشركة والفترة، اضغط «اجلب الشحنات غير المسواة»، وبعدين رحّل
     - الترحيل بيعمل سند دفع للمورد بالمبلغ

  5) /app/rep-custody — عهدة المندوب
     - لازم مخزن عهدة (Warehouse) لكل مندوب، والمخزن المصدر
     - بعد الترحيل: زر «تسوية العهدة» بيسأل على المرتجع، والعجز والزيادة بيتسجلوا لوحدهم

  6) التقارير: /app/query-report/Shipment%20Follow%20Up
                /app/query-report/Shipping%20Settlement%20Summary
                /app/query-report/Rep%20Custody%20On%20Hand
MSG
