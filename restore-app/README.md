# restore-app

تطبيق صغير بيدّي صفحة «النسخ الاحتياطية» تحت Tools، وجواها زرار «استيراد نسخة احتياطية» بيفتح فورم **Database Restore**.

الفورم بياخد ملف الداتابيز (إجباري) وملفات المرفقات (اختيارية)، بيعمل نسخة أمان من الوضع الحالي، وبعدها بيرجّع النسخة في الخلفية، ولو فشلت بيرجّع نسخة الأمان تلقائيًا.

## التثبيت

```bash
cd ~/frappe/frappe-bench
bench get-app /path/to/restore-app
bench --site site1.local install-app restore_app
```

**ملحوظة:** التطبيق ده مش جزء من `customizations/`، فمش بيدخل في الـpayload بتاع المثبتين.
