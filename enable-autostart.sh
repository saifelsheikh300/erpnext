#!/usr/bin/env bash
# enable-autostart.sh - يخلي ERPNext يقوم لوحده بعد ريستارت الجهاز (WSL/أوبونتو)
# الاستخدام:  bash enable-autostart.sh      (هيطلب باسورد sudo مرة واحدة)
# آمن لو اتشغّل أكتر من مرة.
set -uo pipefail

ok()   { printf '  + %s\n' "$*"; }
warn() { printf '  ! %s\n' "$*"; }
bad()  { printf '  x %s\n' "$*"; }

while [ $# -gt 0 ]; do
  case "$1" in
    --bench-dir) BENCH_DIR="${2:-}"; shift 2 ;;
    *) shift ;;
  esac
done

find_bench() {
  local d
  for d in "${BENCH_DIR:-}" "$HOME/frappe/frappe-bench" "$HOME/bench/frappe-bench" \
           /home/*/frappe/frappe-bench /home/*/bench/frappe-bench \
           "$HOME"/*/frappe-bench /root/frappe/frappe-bench; do
    [ -n "$d" ] || continue
    if [ -d "$d/apps" ] && [ -x "$d/env/bin/python" ]; then printf '%s\n' "$d"; return 0; fi
  done
  return 1
}

BENCH_DIR="$(find_bench || true)"
if [ -z "${BENCH_DIR:-}" ]; then
  bad "مش لاقي bench. دوّرت في:"
  for d in "$HOME/frappe/frappe-bench" "$HOME/bench/frappe-bench" /home/*/frappe/frappe-bench "$HOME"/*/frappe-bench; do
    printf '      - %s\n' "$d"
  done
  bad "حدد المسار: BENCH_DIR=/path/to/frappe-bench bash enable-autostart.sh"
  exit 1
fi
ok "المسار: $BENCH_DIR"

if [ "$(id -u)" != "0" ]; then
  warn "محتاج صلاحيات root — هيطلب منك باسورد sudo مرة واحدة"
  exec sudo bash "$0" --bench-dir "$BENCH_DIR"
fi
