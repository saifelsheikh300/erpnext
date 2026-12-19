# كود ERPNext فين؟

الريبو ده مش فيه نسخة منسوخة من كود ERPNext، ومش fork لكودهم. ده مقصود.

## الكود بيتجيب منين

الصور اللي بيشتغل عليها النظام (`frappe/erpnext:v15.129.2`) بتبنيها Frappe نفسها من مستودعاتها الرسمية:

- <https://github.com/frappe/frappe> — الإطار نفسه (فرع `version-15`)
- <https://github.com/frappe/erpnext> — تطبيق ERPNext (فرع `version-15`)

جوّه الـimage الكود موجود في `/home/frappe/frappe-bench/apps/frappe` و`/home/frappe/frappe-bench/apps/erpnext`.

## لو عايز تقراه أو تجرّب عليه على جهازك

```sh
git clone --branch version-15 https://github.com/frappe/frappe
```

```sh
git clone --branch version-15 https://github.com/frappe/erpnext
```

## وليه مش منسوخ هنا

نسخ الكود كله في الريبو (آلاف الملفات) بيعني إن أي تحديث من Frappe بيتحول لمشكلة merge كل مرة، وكل تعديل بنعمله بيتعارض مع التحديث اللي بعده.

بدل كده: التعديلات بتتكتب في app منفصل اسمه `erpnext_custom`، بيتحط في `apps.json` وبيتبني في الـimage مع ERPNext. التفاصيل في `CHANGES.md`.
