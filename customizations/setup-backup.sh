#!/usr/bin/env bash
# يثبّت مشغّل النسخ الاحتياطي المحلي ويجدوله كل 12 ساعة، ويشغّل أول نسخة للتأكد.
# من غير أي سؤال تفاعلي، ومن غير rclone أو Google Drive أو أي بيانات اعتماد.
# درايف اختياري بالكامل ويتربط من جوه البرنامج (Google Settings ثم Google Drive).
set -Eeuo pipefail

SITE="${1:?usage: setup-backup.sh <site> <bench-dir>}"
BENCH_DIR="${2:?usage: setup-backup.sh <site> <bench-dir>}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

RUNNER_DIR="$HOME/.local/bin"
RUNNER="$RUNNER_DIR/erpnext-backup-local"
EVERY_HOURS=12
KEEP=7

say()  { printf '\n==> %s\n' "$*"; }
ok()   { printf '  ✔ %s\n' "$*"; }
warn() { printf '  ⚠ %s\n' "$*"; }

say "النسخ الاحتياطي المحلي كل $EVERY_HOURS ساعة (آخر $KEEP نسخ)"
install -d -m 755 "$RUNNER_DIR"
install -m 755 "$HERE/local-backup.sh" "$RUNNER"
ok "المشغّل اتثبت في $RUNNER"

# إعدادات النسخة بتتقرأ من Backup Settings لو التطبيق مركّب؛ لو مش مركّب بنكمل بالافتراضي.
if (cd "$BENCH_DIR" && bench --site "$SITE" execute accounting_extras.backup.ensure_backup_settings) >/dev/null 2>&1; then
  ok "إعدادات Backup Settings جاهزة (احتفاظ بـ$KEEP نسخ، الفاصل $EVERY_HOURS ساعة)"
else
  warn "تعذر ضبط Backup Settings؛ هنكمل بالاحتفاظ بـ$KEEP نسخ."
fi

systemd_running() {
  command -v systemctl >/dev/null 2>&1 && [ "$(ps -p 1 -o comm= 2>/dev/null)" = "systemd" ]
}

install_systemd_timer() {
  local unit=/etc/systemd/system/erpnext-backup.service
  local timer=/etc/systemd/system/erpnext-backup.timer
  sudo tee "$unit" >/dev/null <<UNIT_END
[Unit]
Description=ERPNext local backup ($SITE)
After=network.target mariadb.service

[Service]
Type=oneshot
User=$USER
Environment=HOME=$HOME
Environment=PATH=$HOME/.local/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
ExecStart=/bin/bash $RUNNER $SITE $BENCH_DIR
UNIT_END
  sudo tee "$timer" >/dev/null <<TIMER_END
[Unit]
Description=Run ERPNext local backup every $EVERY_HOURS hours

[Timer]
OnCalendar=*-*-* 00/$EVERY_HOURS:00:00
Persistent=true
Unit=erpnext-backup.service

[Install]
WantedBy=timers.target
TIMER_END
  sudo systemctl daemon-reload >/dev/null 2>&1 || return 1
  sudo systemctl enable --now erpnext-backup.timer >/dev/null 2>&1 || return 1
}

install_cron_entry() {
  command -v crontab >/dev/null 2>&1 || return 1
  local current new
  current="$(crontab -l 2>/dev/null | grep -v 'erpnext-backup-local' || true)"
  new="$(printf '%s\n' "$current" | sed '/^$/d')
0 */$EVERY_HOURS * * * /bin/bash $RUNNER $SITE $BENCH_DIR >/dev/null 2>&1
@reboot /bin/bash $RUNNER $SITE $BENCH_DIR >/dev/null 2>&1"
  printf '%s\n' "$new" | crontab -
}

if systemd_running && install_systemd_timer; then
  ok "المجدول: systemd timer (erpnext-backup.timer) كل $EVERY_HOURS ساعة، وPersistent=true يعني بيشتغل بعد إعادة التشغيل."
elif install_cron_entry; then
  ok "المجدول: cron كل $EVERY_HOURS ساعة + @reboot، فبيشتغل بعد إعادة التشغيل."
else
  warn "مقدرتش أضيف مجدول تلقائي (لا systemd ولا cron متاح). المشغّل موجود، وشغّله يدويًا أو من cron بتاعك:"
  warn "  /bin/bash $RUNNER $SITE $BENCH_DIR"
fi

say "أول نسخة احتياطية (للتحقق)"
if bash "$RUNNER" "$SITE" "$BENCH_DIR" --force; then
  ok "النسخة الاحتياطية المحلية اشتغلت."
  echo
  echo "  آخر الملفات في $( [ -d "$BENCH_DIR/sites/$SITE/private/backups" ] && echo "$BENCH_DIR/sites/$SITE/private/backups" ):"
  ls -lht "$BENCH_DIR/sites/$SITE/private/backups" 2>/dev/null | head -6 | sed 's/^/    /'
else
  warn "أول نسخة فشلت. راجع: ~/.local/state/erpnext-backup/$SITE.log"
fi

say "Google Drive (اختياري)"
echo "  النسخ المحلي شغال لوحده ومش محتاج درايف. لو حبيت ترفع نسخة على درايف، اربطه من جوه البرنامج:"
echo "    1) Google Settings: فعّل Enable وحط Client ID و Client Secret من مشروعك في Google Cloud."
echo "    2) Google Drive: فعّل Enable، اكتب Backup Folder Name، واختار Frequency."
echo "    3) اضغط Authorize Google Drive Access ووافق بحسابك."
echo "  كل تثبيت بيربط حساب صاحبه، ومفيش أي بيانات اعتماد متخزنة في الكود أو في الريبو."
exit 0
