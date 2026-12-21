# easyorders_bridge

تطبيق Frappe صغير بيربط ERPNext بمتجر EasyOrders:

- يستقبل webhooks المتجر (طلب جديد، تغيّر حالة الطلب) ويتحقق من التوقيع.
- يعمل Sales Order أو Sales Invoice (حسب الإعداد) من الطلب، ويطابق العميل بالموبايل والصنف بالـ SKU.
- يعمل Payment Entry للدفع عند الاستلام لما الطلب يبقى مدفوع.
- يدفع المخزون لـ EasyOrders بعد أي حركة مخزون أو بشكل دوري.
- بيسجل كل نداء API في `EasyOrders Log`.

التركيب والإعداد: `customizations/INSTALL.md` في الريبو، والقسم الخاص بـ EasyOrders في `SETUP.md`.
