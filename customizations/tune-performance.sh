#!/usr/bin/env bash
# Conservative, idempotent MariaDB memory tuning for ERPNext installations.
set -Eeuo pipefail

TOTAL_KB="$(awk '/^MemTotal:/ {print $2; exit}' /proc/meminfo)"
[[ "$TOTAL_KB" =~ ^[0-9]+$ ]] || { echo "مش قادر أقرأ حجم الذاكرة؛ تخطيت ضبط MariaDB." >&2; exit 1; }
POOL_MB=$(( TOTAL_KB / 1024 / 4 ))
(( POOL_MB < 256 )) && POOL_MB=256
(( POOL_MB > 4096 )) && POOL_MB=4096

if [ -d /etc/mysql/mariadb.conf.d ]; then
  CONF_DIR=/etc/mysql/mariadb.conf.d
elif [ -d /etc/mysql/conf.d ]; then
  CONF_DIR=/etc/mysql/conf.d
else
  echo "مجلد إعدادات MariaDB مش موجود؛ تخطيت الضبط." >&2
  exit 1
fi
TARGET="$CONF_DIR/99-erpnext-performance.cnf"
TMP="$(mktemp)"
BACKUP="$(mktemp)"
HAD_TARGET=0
cleanup() { rm -f "$TMP" "$BACKUP"; }
trap cleanup EXIT
printf '[mysqld]\ninnodb_buffer_pool_size=%sM\n' "$POOL_MB" > "$TMP"
if sudo cmp -s "$TMP" "$TARGET"; then
  echo "MariaDB performance setting already matches: innodb_buffer_pool_size=${POOL_MB}M"
  exit 0
fi
if sudo test -f "$TARGET"; then
  sudo cp "$TARGET" "$BACKUP"
  HAD_TARGET=1
fi
sudo install -m 644 "$TMP" "$TARGET"
restart_database() {
  if command -v systemctl >/dev/null 2>&1 && [ "$(ps -p 1 -o comm= 2>/dev/null || true)" = systemd ]; then
    sudo systemctl restart mariadb
  else
    sudo service mariadb restart
  fi
}
if restart_database && { sudo systemctl is-active --quiet mariadb 2>/dev/null || sudo service mariadb status >/dev/null 2>&1; }; then
  echo "MariaDB tuned: innodb_buffer_pool_size=${POOL_MB}M (25% RAM, capped at 4096M)."
else
  echo "MariaDB did not restart with the tuning file; restoring the previous settings." >&2
  if [ "$HAD_TARGET" = 1 ]; then sudo install -m 644 "$BACKUP" "$TARGET"; else sudo rm -f "$TARGET"; fi
  restart_database || true
  exit 1
fi
