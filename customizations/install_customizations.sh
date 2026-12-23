#!/usr/bin/env bash
# Apply the SHARH ERPNext customizations to a site (idempotent, safe to re-run).
# Usage: bash customizations/install_customizations.sh <site> [bench-dir]
set -euo pipefail


SITE="${1:?usage: install_customizations.sh <site> [bench-dir]}"
BENCH_DIR="${2:-$HOME/frappe/frappe-bench}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"


say() { printf '\n==> %s\n' "$*"; }
die() { printf '\n[FAILED] %s\n' "$*" >&2; exit 1; }


say "0/7 checks before we touch anything"
[ -d "$BENCH_DIR" ] || die "no bench at $BENCH_DIR. pass the right path: bash customizations/install_customizations.sh $SITE /path/to/frappe-bench"
[ -f "$BENCH_DIR/sites/$SITE/site_config.json" ] || die "site $SITE not found in $BENCH_DIR/sites. check the site name with: ls $BENCH_DIR/sites"
command -v bench >/dev/null 2>&1 || die "the bench command is not in PATH. open a new terminal or run: export PATH=\$HOME/.local/bin:\$PATH"
cd "$BENCH_DIR"
install -d -m 755 "$HOME/.local/bin"
# مشغّل النسخ الاحتياطي اللي Backup Settings جوه ERPNext بينده عليه. بنحطّه هنا بس،
# والجدولة والميعاد وعدد النسخ كلها من جوه البرنامج (Settings ← Backup Settings) —
# مفيش cron ولا timer بيتظبط من السكريبت.
install -m 755 "$HERE/local-backup.sh" "$HOME/.local/bin/erpnext-backup-local"
bench --site "$SITE" list-apps | cut -d' ' -f1 | grep -qx erpnext || die "erpnext is not installed on $SITE. run: bench --site $SITE install-app erpnext"
echo "ok: bench=$BENCH_DIR site=$SITE erpnext=installed"


say "1/7 enable server scripts (site config)"
bench --site "$SITE" set-config server_script_enabled 1


say "2/7 plex_theme app (Arabic font)"
if [ ! -d "$BENCH_DIR/apps/plex_theme" ]; then
  cp -r "$HERE/apps/plex_theme" "$BENCH_DIR/apps/plex_theme"; rm -rf "$BENCH_DIR/apps/plex_theme/.git"; uv pip install -e apps/plex_theme --python env/bin/python; grep -qx plex_theme sites/apps.txt || echo plex_theme >> sites/apps.txt
else
  echo "apps/plex_theme already there - not downloading it again"
fi
if ! bench --site "$SITE" list-apps | cut -d' ' -f1 | grep -qx plex_theme; then
  bench --site "$SITE" install-app --force plex_theme
else
  echo "plex_theme already installed on $SITE"
fi


say "3/7 custom fields, scripts, item group codes, translations"
bench --site "$SITE" execute plex_theme.setup.run --kwargs "{\"repo_dir\": \"$HERE\"}"


say "4/7 build assets and clear cache"
bench build --app plex_theme
bench --site "$SITE" clear-cache


say "5/7 check the result"
bench --site "$SITE" execute plex_theme.setup.check


say "6/7 shipping_custody app (شركات الشحن وعهدة المناديب)"
if [ -d "$HERE/apps/shipping_custody" ]; then
  if [ ! -d "$BENCH_DIR/apps/shipping_custody" ]; then
    cp -r "$HERE/apps/shipping_custody" "$BENCH_DIR/apps/shipping_custody"; rm -rf "$BENCH_DIR/apps/shipping_custody/.git"; uv pip install -e apps/shipping_custody --python env/bin/python; grep -qx shipping_custody sites/apps.txt || { [ -n "$(tail -c1 sites/apps.txt)" ] && echo >> sites/apps.txt; echo shipping_custody >> sites/apps.txt; }
  else
    echo "apps/shipping_custody already there - copying the current files over it"
    cp -r "$HERE/apps/shipping_custody/." "$BENCH_DIR/apps/shipping_custody/"
  fi
  if ! bench --site "$SITE" list-apps | cut -d' ' -f1 | grep -qx shipping_custody; then
    bench --site "$SITE" install-app --force shipping_custody
  else
    echo "shipping_custody already installed on $SITE"
  fi
  bench build --app shipping_custody
  bench --site "$SITE" clear-cache

  say "6b) Clean up stale Shipping Custody module definitions left by failed installs before migrate"
  bench --site "$SITE" execute shipping_custody.setup.cleanup_stale_module_defs
else
  echo "apps/shipping_custody مش موجود في الريبو - اتخطّى"
fi

say "7/7 done - what to check in the browser"
cat <<'MSG'
  /app/stock            -> cards: total stock value / total warehouses / active items (Arabic)
  /app/item/new         -> item code fills automatically after choosing the item group
  /app/item-group       -> every group has a code in "كود المجموعة"
  /app/shipping-settings, /app/shipment, /app/rep-custody -> شركات الشحن وعهدة المناديب (قسم 10 في SETUP.md)
MSG
