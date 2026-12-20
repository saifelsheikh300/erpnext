#!/usr/bin/env bash
# Apply the SHARH ERPNext customizations to a site (idempotent, safe to re-run).
# Usage: bash customizations/install_customizations.sh <site> [bench-dir]
set -euo pipefail

SITE="${1:?usage: install_customizations.sh <site> [bench-dir]}"
BENCH_DIR="${2:-$HOME/frappe-bench}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

say() { printf '\n==> %s\n' "$*"; }

cd "$BENCH_DIR"

say "1/5 enable server scripts"
bench --site "$SITE" set-config server_script_enabled 1

say "2/5 plex_theme app (Arabic font)"
if [ ! -d "$BENCH_DIR/apps/plex_theme" ]; then
  bench get-app "$HERE/apps/plex_theme"
fi
if ! bench --site "$SITE" list-apps | grep -qx plex_theme; then
  bench --site "$SITE" install-app plex_theme
fi

say "3/5 custom fields, scripts, item group codes, translations"
bench --site "$SITE" execute plex_theme.setup.run --kwargs "{\"repo_dir\": \"$HERE\"}"

say "4/5 build assets and clear cache"
bench build --app plex_theme
bench --site "$SITE" clear-cache

say "5/5 done - what to check in the browser"
cat <<'MSG'
  /app/stock           -> cards: total stock value / total warehouses / active items (Arabic)
  /app/stock-entry/new -> title: new stock entry , field: stock entry type (Arabic)
  /app/item/new        -> item code fills automatically after choosing the item group
MSG
