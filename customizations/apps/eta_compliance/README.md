# eta_compliance

تطبيق Frappe بيوصّل ERPNext v15 بالفاتورة الإلكترونية المصرية (ETA — مصلحة الضرائب المصرية):

- بيحوّل Sales Invoice و POS Invoice لمستند ETA بصيغة JSON (Invoice v1.0).
- بيوقّعه بشهادة الـ eSeal (توقيع CADES-BES) بعد ما يعمل الـ canonical serialization اللي ETA بتطلبه.
- بيبعته على `POST /api/v1.0/documentsubmissions/` مع retry على التحديثات وأخطاء السيرفر.
- بيحفظ الـ UUID والـ Long ID والحالة على الفاتورة، وكل محاولة في `ETA Submission Log`.
- زرار «إرسال للفاتورة الإلكترونية» على الفاتورة، وإرسال تلقائي بعد الترحيل لو الإعداد مفعّل.
- متابعة حالة المستند من ETA (`/documents/{uuid}/details`) وإعادة الإرسال وإلغاء المستند.

التركيب: `customizations/install_eta_compliance.sh`. الإعداد والتسجيل: قسم «الفاتورة الإلكترونية» في `SETUP.md`.

## اللي محتاج قرار من سيف قبل التشغيل

| الحاجة | من فين |
| --- | --- |
| البيئة (Sandbox ولا Production) | قرار منه — الأفضل يبدأ Sandbox |
| Client ID و Client Secret | من بوابة ETA بعد تسجيل نظام ERP |
| شهادة التوقيع (eSeal) وكلمة سرها | من ETA أو من مزود الشهادة |
| Activity Code | من بيانات النشاط الضريبي المسجل |
| Branch ID | كود الفرع المسجل في مصلحة الضرائب |
| كود كل صنف (EGS/GS1) ووحدة القياس | من كتالوج الأكواد المسجل |

مفيش أي سر مكتوب في الكود: الـ Client Secret وكلمات السر بتتخزن مشفّرة في قاعدة بيانات الموقع (Password fields)، والشهادة بتتحفظ كملف في ملفات الموقع.

## اللي لسه مش متعمل (TODO موثّق)

- **إشعارات الدائن (Credit/Debit Note)**: الـ builder بيطلع فاتورة (`documentType = i`) بس. المرتجع في ERPNext مش بيتبعت حاليًا — محتاج schema الـ Credit Note v1.0 ومرجع الفاتورة الأصلية.
- **الإيصال الإلكتروني (e-receipt)**: POS Invoice بيتبعت حاليًا كفاتورة عادية. B2C ليه مستند Receipt v1.2 مختلف (batch + toolkit QR) — مش متعمل.
- **QR**: الفاتورة المطبوعة المفروض تتطبع من PDF اللي ETA بتديه (`/documents/{uuid}/pdf`). الـ TLV في `qr.py` للطباعة المحلية، وترتيب الـ tags محتاج تأكيد من توثيق ETA (مكتوب في الملف).
- **شهادة على توكن (USB)**: التطبيق بيوقّع من ملف PKCS#12. لو الشهادة على توكن مش بيتصدّر، محتاج خدمة توقيع خارجية.
- **أكثر من شركة**: الإعدادات لشركة واحدة في الموقع (زي معظم التركيبات).
- **الضريبة على مستوى الفاتورة**: بتتوزّع على السطور بنسبة صافي كل سطر؛ لو الإجمالي مش مطابق لـ ERPNext بأكتر من قرش، التطبيق بيرفض الإرسال بدل ما يبعت أرقام غلط.

## الاختبارات

```bash
cd ~/frappe/frappe-bench
bench --site site1.local run-tests --module eta_compliance.tests.test_signing
bench --site site1.local run-tests --module eta_compliance.tests.test_builder
bench --site site1.local run-tests --module eta_compliance.tests.test_qr
```

الاختبارات دي مش محتاجة قاعدة بيانات ولا اتصال بـ ETA: بتختبر الـ canonical serialization، والتوقيع (وبتتحقق منه بـ openssl لو موجود)، وحساب الإجماليات، وتوزيع الضريبة، وترميز QR.
