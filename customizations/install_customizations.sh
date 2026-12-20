#!/usr/bin/env bash
# Apply the SHARH ERPNext customizations to a site (idempotent, safe to re-run).
# Usage: bash customizations/install_customizations.sh <site> [bench-dir]
set -euo pipefail


SITE="${1:?usage: install_customizations.sh <site> [bench-dir]}"
BENCH_DIR="${2:-$HOME/frappe/frappe-bench}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"


say() { printf '\n==> %s\n' "$*"; }
die() { printf '\n[FAILED] %s\n' "$*" >&2; exit 1; }


say "0/6 checks before we touch anything"
[ -d "$BENCH_DIR" ] || die "no bench at $BENCH_DIR. pass the right path: bash customizations/install_customizations.sh $SITE /path/to/frappe-bench"
[ -f "$BENCH_DIR/sites/$SITE/site_config.json" ] || die "site $SITE not found in $BENCH_DIR/sites. check the site name with: ls $BENCH_DIR/sites"
command -v bench >/dev/null 2>&1 || die "the bench command is not in PATH. open a new terminal or run: export PATH=\$HOME/.local/bin:\$PATH"
cd "$BENCH_DIR"
bench --site "$SITE" list-apps | cut -d' ' -f1 | grep -qx erpnext || die "erpnext is not installed on $SITE. run: bench --site $SITE install-app erpnext"
echo "ok: bench=$BENCH_DIR site=$SITE erpnext=installed"


say "1/6 enable server scripts (site config)"
bench --site "$SITE" set-config server_script_enabled 1


say "2/6 plex_theme app (Arabic font)"
if [ ! -d "$BENCH_DIR/apps/plex_theme" ]; then
  cp -r "$HERE/apps/plex_theme" "$BENCH_DIR/apps/plex_theme"; rm -rf "$BENCH_DIR/apps/plex_theme/.git"; uv pip install -e apps/plex_theme --python env/bin/python; grep -qx plex_theme sites/apps.txt || echo plex_theme >> sites/apps.txt
else
  echo "apps/plex_theme already there - not downloading it again"
fi
if ! bench --site "$SITE" list-apps | cut -d' ' -f1 | grep -qx plex_theme; then
  bench --site "$SITE" install-app plex_theme
else
  echo "plex_theme already installed on $SITE"
fi


say "3/6 custom fields, scripts, item group codes, translations"
bench --site "$SITE" execute plex_theme.setup.run --kwargs "{\"repo_dir\": \"$HERE\"}"


say "4/6 build assets and clear cache"
bench build --app plex_theme
bench --site "$SITE" clear-cache


say "5/6 check the result"
bench --site "$SITE" execute plex_theme.setup.check


say "6/6 done - what to check in the browser"
cat <<'MSG'
  /app/stock            -> cards: total stock value / total warehouses / active items (Arabic)
  /app/item/new         -> item code fills automatically after choosing the item group
  /app/item-group       -> every group has a code in "كود المجموعة"
MSG
