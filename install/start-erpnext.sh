#!/usr/bin/env bash
# تشغيل ERPNext بإيدك، لو خدمة systemd مش شغالة عندك.
# الاستخدام: bash ~/src/erpnext-main/install/start-erpnext.sh
set -u
export PATH="$HOME/.local/bin:$PATH"
sudo systemctl start mariadb redis-server 2>/dev/null || true
cd "$HOME/frappe/frappe-bench" || exit 1
echo "افتح المتصفح على http://localhost:8000"
echo "(سيب الشباك ده مفتوح، لو قفلته الموقع بيقف)"
exec bench start
