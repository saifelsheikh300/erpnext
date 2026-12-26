#!/usr/bin/env bash
# Apply the SHARH ERPNext customizations to a site (idempotent, safe to re-run).
# Usage: bash customizations/install_customizations.sh <site> [bench-dir]
set -euo pipefail


SITE="${1:?usage: install_customizations.sh <site> [bench-dir]}"
BENCH_DIR="${2:-$HOME/frappe/frappe-bench}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"


say() { printf '\n==> %s\n' "$*"; }

# --- sites/apps.txt helpers -------------------------------------------------
# bench بيكتب apps.txt أحيانًا من غير سطر جديد في الآخر، فأي إضافة بعد كده بتتلزق
# في الاسم اللي قبلها (زي shipping_custodyplex_theme) والتطبيق مش بيتعرّف.
# الدالتين دول بيضمنوا إن كل اسم على سطر لوحده، وبيصلّحوا اللزق لو حصل قبل كده.
apps_txt_add() { # $1 = اسم التطبيق
  local app="$1"
  touch sites/apps.txt
  if [ -s sites/apps.txt ] && [ -n "$(tail -c1 sites/apps.txt)" ]; then echo >> sites/apps.txt; fi
  grep -qxF "$app" sites/apps.txt || echo "$app" >> sites/apps.txt
}

apps_txt_normalize() { # يفصل الأسماء الملزوقة ويتأكد إن الملف منتهي بسطر جديد
  local line a b tmp found
  [ -f sites/apps.txt ] || { : > sites/apps.txt; return 0; }
  tmp="$(mktemp)"
  : > "$tmp"
  while IFS= read -r line || [ -n "$line" ]; do
    line="$(printf '%s' "$line" | tr -d '\r' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')"
    [ -n "$line" ] || continue
    if grep -qxF "$line" "$tmp"; then continue; fi
    if [ -d "apps/$line" ]; then printf '%s\n' "$line" >> "$tmp"; continue; fi
    found=0
    for a in $(ls apps 2>/dev/null || true); do
      case "$line" in
        "$a"?*)
          b="${line#"$a"}"
          if [ -d "apps/$b" ]; then
            printf '%s\n%s\n' "$a" "$b" >> "$tmp"
            found=1
            break
          fi
          ;;
      esac
    done
    if [ "$found" = 1 ]; then continue; fi
    echo "  ⚠ سطر غلط في sites/apps.txt اتشال: $line (مش اسم تطبيق موجود في apps/)" >&2
  done < sites/apps.txt
  cat "$tmp" > sites/apps.txt
  rm -f "$tmp"
}

die() { printf '\n[FAILED] %s\n' "$*" >&2; exit 1; }


say "0/7 checks before we touch anything"
[ -d "$BENCH_DIR" ] || die "no bench at $BENCH_DIR. pass the right path: bash customizations/install_customizations.sh $SITE /path/to/frappe-bench"
[ -f "$BENCH_DIR/sites/$SITE/site_config.json" ] || die "site $SITE not found in $BENCH_DIR/sites. check the site name with: ls $BENCH_DIR/sites"
command -v bench >/dev/null 2>&1 || die "the bench command is not in PATH. open a new terminal or run: export PATH=\$HOME/.local/bin:\$PATH"
cd "$BENCH_DIR"
apps_txt_normalize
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
  cp -r "$HERE/apps/plex_theme" "$BENCH_DIR/apps/plex_theme"; rm -rf "$BENCH_DIR/apps/plex_theme/.git"; uv pip install -e apps/plex_theme --python env/bin/python
else
  echo "apps/plex_theme already there - not downloading it again"
fi
apps_txt_add plex_theme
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
    cp -r "$HERE/apps/shipping_custody" "$BENCH_DIR/apps/shipping_custody"; rm -rf "$BENCH_DIR/apps/shipping_custody/.git"; uv pip install -e apps/shipping_custody --python env/bin/python
  else
    echo "apps/shipping_custody already there - copying the current files over it"
    cp -r "$HERE/apps/shipping_custody/." "$BENCH_DIR/apps/shipping_custody/"
  fi
  apps_txt_add shipping_custody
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

say "8/8 Flow (الـAI بتاع frappe v16)"
if [ -f "$HERE/install_flow.sh" ]; then
  if bash "$HERE/install_flow.sh" "$SITE" "$BENCH_DIR"; then
    echo "  ✔ Flow اتسطّب — افتح /flow أو زرار Flow في شريط الديسك"
  else
    echo "  ⚠ تسطيب Flow رجّع خطأ؛ باقي التخصيصات شغالة. تقدر تشغّله لوحده: bash $HERE/install_flow.sh $SITE $BENCH_DIR" >&2
  fi
else
  echo "  install_flow.sh مش موجود — اتخطّى"
fi
