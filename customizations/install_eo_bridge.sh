#!/usr/bin/env bash
# Install the eo_bridge app on a site (idempotent, safe to re-run).
# Usage: bash customizations/install_eo_bridge.sh <site> [bench-dir]
set -euo pipefail

SITE="${1:?usage: install_eo_bridge.sh <site> [bench-dir]}"
BENCH_DIR="${2:-$HOME/frappe/frappe-bench}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$(cd "$HERE/../eo_bridge" 2>/dev/null && pwd || true)"

say() { printf '\n==> %s\n' "$*"; }
die() { printf '\n[FAILED] %s\n' "$*" >&2; exit 1; }

say "0/4 checks"
[ -d "$BENCH_DIR" ] || die "no bench at $BENCH_DIR"
[ -f "$BENCH_DIR/sites/$SITE/site_config.json" ] || die "site $SITE not found in $BENCH_DIR/sites"
[ -n "$SRC" ] || die "eo_bridge/ not found next to customizations/ - run this from a full checkout of the repo"
command -v bench >/dev/null 2>&1 || die "bench is not in PATH: export PATH=$HOME/.local/bin:$PATH"
cd "$BENCH_DIR"

say "1/4 copy the app into apps/eo_bridge"
rm -rf apps/eo_bridge
cp -r "$SRC" apps/eo_bridge

say "2/4 install it into the bench environment"
( uv pip install -e apps/eo_bridge --python env/bin/python || env/bin/pip install -e apps/eo_bridge ) >/dev/null

say "3/4 register it in sites/apps.txt"
grep -qx eo_bridge sites/apps.txt || { [ -s sites/apps.txt ] && sed -i -e '$a\' sites/apps.txt; printf 'eo_bridge\n' >> sites/apps.txt; }

say "4/4 install it on $SITE"
bench --site "$SITE" install-app --force eo_bridge
bench --site "$SITE" clear-cache >/dev/null 2>&1 || true
echo "OK: eo_bridge installed on $SITE"
