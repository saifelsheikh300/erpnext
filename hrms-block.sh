# ------------------------------------------------------- 11هـ) HR (إجباري)
# hrms أساسية (موارد بشرية ورواتب). بنثبت نسخة مثبتة متوافقة مع v15، ولو الفحص
# في الآخر لقى نقص بنقول بصراحة — من غير ما نرجّع ERPNext نفسه.
HRMS_COMMIT="${HRMS_COMMIT:-d3234063835fc4d1612ba0db2e2ce3ad7211a7b2}"
say "11هـ) تثبيت HR (hrms)"
if installed hrms; then
  ok "hrms مركّب"
else
  if [ ! -d apps/hrms/hrms/hooks.py ]; then
    if ! bench get-app --branch version-15 https://github.com/frappe/hrms; then
      warn "تعذر تنزيل hrms (يمكن مفيش إنترنت)؛ باقي التثبيت شغال."
    fi
  fi
  if [ -d apps/hrms/.git ] && [ -d apps/hrms/hrms/hooks.py ]; then
    if git -C apps/hrms checkout -q "$HRMS_COMMIT" 2>/dev/null; then
      ok "hrms على النسخة المثبتة (commit مثبت)"
    else
      warn "مقدرتش أنزّل النسخة المثبتة من hrms؛ هكمل على فرع version-15."
    fi
  fi
  if [ -d apps/hrms/hrms/hooks.py ]; then
    uv pip install -e apps/hrms --python env/bin/python >/dev/null 2>&1 || true
    addapp hrms
    bench --site "$SITE" install-app --force hrms || warn "install-app hrms رجّع خطأ"
  fi
fi
HR_OK=1
for _dt in "Employee" "Payroll Entry" "Salary Slip"; do
  _got="$(bench --site "$SITE" execute frappe.db.exists --args "[\"DocType\", \"$_dt\"]" 2>/dev/null || true)"
  printf '%s' "$_got" | grep -q "$_dt" || HR_OK=0
done
if [ "$HR_OK" = "1" ]; then
  ok "الموارد البشرية والرواتب موجودين: Employee + Payroll Entry + Salary Slip"
else
  warn "الموارد البشرية أو الرواتب ناقصة. ERPNext نفسه شغال عادي."
  warn "للتثبيت اليدوي: bench get-app --branch version-15 https://github.com/frappe/hrms && bench --site $SITE install-app hrms && bench --site $SITE migrate"
fi

