# EO Bridge — ربط إيزي أوردرز بـ ERPNext

تطبيق Frappe واحد بيعمل حاجتين، في اتجاهين مختلفين:

1. **داخل:** يستقبل أحداث إيزي أوردرز (ويب هوك)، يخزنها زي ما هي، ويعمل منها **Sales Order مسودة** للمراجعة، ويتابع تغيّر حالة الطلب.
2. **خارج:** يدفع **كميات المخزون** من ERPNext لإيزي أوردرز كل 15 دقيقة.

**القاعدة الحاكمة: ERPNext هو المصدر الوحيد للمخزون.** المتجر بياخد الأرقام منه، ومش بيغيّرها أبدًا. التطبيق **لا يعمل فاتورة ولا إذن تسليم ولا أي حركة مخزون**، ومش بيقرأ كميات من إيزي أوردرز ولا بيكتبها في ERPNext.

المسار ثابت لأن الويب هوكين على أكونت إبراهيم متسجلين عليه بالفعل:

```
https://<site>/api/method/eo_bridge.api.webhook
```

---

## 1) المتطلبات

- Frappe v15 و ERPNext v15 على نفس السايت.
- عامل طابور ومجدول شغالين (`bench worker` + `bench schedule`).
- مفتاح API من إيزي أوردرز:
  - **للقراءة**: `orders:read` (بيستخدمه التطبيق في جلب طلب مش مسجل عندنا، وفي المطابقة اليومية).
  - **للمزامنة**: `products:update` — **مش مضاف على المفتاح الحالي**، وبيتضاف في خطوة منفصلة بعد تفعيل المتجر.
- سيكرتين ويب هوك: واحد لحدث الطلبات وواحد لحدث الحالة.

## 2) التثبيت

```bash
cp -r eo_bridge ~/frappe-bench/apps/eo_bridge

cd ~/frappe-bench
bench --site <site> install-app eo_bridge
bench --site <site> migrate
bench build --app eo_bridge
bench restart
```

التثبيت بيضيف الحقول المخصصة:

| DocType | الحقول |
|---|---|
| Sales Order / Sales Invoice / Delivery Note | `custom_eo_order_id`، `custom_eo_status` |
| Item | `custom_eo_sku`، `custom_eo_product_taager_code`، `custom_eo_variant_taager_code` |

حقول الـItem هي مفتاح مزامنة الكميات: الصنف اللي مش عليه كود إيزي أوردرز مش بيتزامن. التطبيق بيعبيها تلقائيًا لما أول طلب يطابق الصنف.

## 3) الإعدادات

`EO Bridge Settings`:

| القسم | الحقل | المعنى |
|---|---|---|
| EasyOrders | `eo_store_id` | معرّف المتجر. أي حدث من متجر تاني يتحجز للفحص |
| | `eo_api_key` | المفتاح (قراءة + تحديث كميات) |
| | `eo_api_base` | اتركه فاضي للموقع الرسمي. بيقبل **الدومين بس** (`api.easy-orders.net`) أو الرابط كامل — التطبيق بيضيف `/api/v1/external-apps` لوحده لو مش موجودة. للاختبار: `http://127.0.0.1:8077` |
| | `secret_orders` | سيكرت ويب هوك "طلبات جديدة" |
| | `secret_status` | سيكرت ويب هوك "تحديث الحالة" |
| ERPNext | `company` | الشركة (مطلوبة) |
| | `warehouse` | المخزن اللي بتتقرأ منه الكميات (مطلوب) |
| | `customer_group` / `territory_default` | افتراضيات العميل الجديد |
| | `shipping_item` | صنف خدمة الشحن لما `shipping_cost > 0` |
| | `selling_price_list` | اختياري. لو فاضي: `Selling Settings` ثم أول Price List مفعّلة للبيع. لو مفيش أي واحدة، التطبيق بيرفض برسالة واضحة بدل `MandatoryError` |
| | `delivery_lead_days` | مدة التسليم المضافة لتاريخ الطلب |
| Modes | `order_submit_mode` | `draft` (افتراضي) أو `auto` — **الترحيل مش بيعمل حركة مخزون** |
| | `auto_customer` | إنشاء عميل جديد بالهاتف (افتراضي: مفعّل) |
| | `auto_item` | إنشاء أصناف (افتراضي: **مقفول**) |
| | `auto_cancel_refund` | إلغاء/استرجاع تلقائي (افتراضي: **مقفول**) |
| Stock Sync | `sync_enabled` | تشغيل دفع الكميات (افتراضي: **مقفول**) |
| | `sync_mode` | `daily` (افتراضي) أو `interval` |
| | `sync_hour` | ساعة المزامنة اليومية، افتراضي **23** (بتوقيت السيرفر) |
| | `sync_interval_minutes` | لما الوضع `interval`، افتراضي 15 |
| | `sync_max_per_run` | 30 (الحد 40 طلب/دقيقة لكل مفتاح) |
| | `sync_now` | زرار **«زامن دلوقتي»** — مزامنة فورية في الخلفية |
| | `last_sync_at` / `last_success_at` / `last_error` | آخر محاولة / آخر نجاح / سبب آخر فشل (تلقائي) |
| Payments | `payment_method_map` | طريقة الدفع في إيزي أوردرز ← Mode of Payment + علامة COD |
| Operations | `max_retries` / `retention_days` | 5 محاولات / 90 يوم للـpayload |
| | `reconcile_enabled` | مطابقة يومية للأوردرات المفتوحة (مقفولة) |

الشركة والمخزن بيتقروا وقت التشغيل. لو أي واحد فاضي، الـwebhook بيرفض بـ`settings_incomplete` و503 برسالة واضحة، مش بيخمّن.

## 4) اللي بيحصل فعلًا

**أ) طلب جديد** → `Sales Order` **مسودة** + `EO Order Link` بحالة `pending` و`needs_review = submit_pending`. مفيش فاتورة، مفيش إذن تسليم، مفيش حركة مخزون.

**ب) تغيير حالة** → يتكتب في `custom_eo_status` و`EO Order Link.status`، وبيرفع `needs_review` بسبب واضح:

| الحالة | سبب المراجعة | اللي الموظف بيعمله |
|---|---|---|
| `paid` / `delivered` | `invoice_pending` | فاتورة/تحصيل |
| `processing` / `waiting_for_pickup` / `in_delivery` | `stock_action_pending` | حركة المخزون بنفسه في ERPNext |
| `canceled` | `cancel_pending` | إلغاء |
| `returning_from_delivery` | `return_pending` | مرتجع |
| `request_refund` / `refund_in_progress` / `refunded` | `refund_review` | إشعار دائن/استرجاع |
| `paid_failed` | `payment_review` | مراجعة الدفع |
| `pending` / `confirmed` / `pending_payment` | — | تسجيل فقط |

**ج) مزامنة الكميات (ERPNext → EasyOrders)**

**الوقت بيتحكم فيه من الإعدادات:**

| `sync_mode` | السلوك |
|---|---|
| `daily` (الافتراضي) | مرة واحدة في اليوم عند `sync_hour` — الافتراضي **11 بالليل** بتوقيت السيرفر |
| `interval` | كل `sync_interval_minutes` (افتراضي 15) |

- الجدولة بتتفحص كل 5 دقايق، فلو الساعة عدّت والجهاز كان مقفول، أول ما يقوم بيزامن فورًا (catch-up).
- **زرار «زامن دلوقتي»** في الإعدادات بيشغّل مزامنة فورية في الخلفية بدون انتظار الموعد.

**إيه اللي بيتبعت:**

- المصدر: `Bin.actual_qty` للصنف في `warehouse` المحدد.
- الهدف: `PATCH /api/v1/external-apps/products/sku/:sku/quantity` أو `.../variants/:product_taager/:variant_taager/quantity` بجسم `{"quantity": N}`.
- بيتبعت **بس اللي اتغير**: الكمية الحالية ≠ آخر كمية اتقالت للمتجر بنجاح.
- كل محاولة تتسجل في `EO Stock Sync Log` (الصنف، الكود، الكمية القديمة والجديدة، الحالة، كود HTTP، الرد).

**لو فشلت (نت قطع، جهاز كان مقفول، 401، 429):**

- بتعيد كل **5 دقايق** لحد ما تنجح — مش بتستنى لبكره. أول ما النت يرجع أو الصلاحية تتضاف، الأرقام تتظبط لوحدها.
- `last_error` في الإعدادات بيقول آخر سبب فشل، و`last_success_at` بيقول آخر نجاح، عشان الحالة تبان من غير ما حد يسأل.
- **`last_error` مبيتمسحش غير لما كل الأصناف المعلّقة تنجح.** مزامنة مفيش فيها حاجة مستحقة مبتلمسش لا الخطأ ولا وقت النجاح، والفورم بيعرض عدد الأصناف الفاشلة المستنية إعادة — فالخطأ مبيختفيش من الشاشة وصنف لسه فاشل.
- 429 (تجاوز حد المعدل) بيوقف الدفعة الحالية والباقي بيكمّل في المحاولة اللي بعدها.
- إيقاف المحاولات: اقفل `sync_enabled`.

**حد المعدل:** 40 طلب/دقيقة لكل مفتاح — التطبيق بيفصل ثانيتين بين كل نداء وبيسقّف `sync_max_per_run`.
**مفيش سحب كميات من المتجر**، ولا كتابة كميات في ERPNext.

## 4.1) عنوان الـAPI (`eo_api_base`)

التطبيق بيبني كل نداء باسم الأساس + المسار (`products/sku/SKU-1/quantity`)، فالمسار `/api/v1/external-apps` لازم يكون جزء من الأساس. عشان محدش يقع في الفخ ده، التطبيق بيقبل أي شكل ويطبّعه:

| اللي تكتبه | اللي بيتنفذ فعليًا |
|---|---|
| (فاضي) | `https://api.easy-orders.net/api/v1/external-apps` |
| `api.easy-orders.net` | `https://api.easy-orders.net/api/v1/external-apps` |
| `https://api.easy-orders.net` | `https://api.easy-orders.net/api/v1/external-apps` |
| `https://api.easy-orders.net/api/v1/external-apps/` | نفس القيمة بدون سلاش في الآخر |
| `http://127.0.0.1:8077` | `http://127.0.0.1:8077/api/v1/external-apps` |

وقت الحفظ: لو القيمة اتطبّعت، بيظهر تنبيه بالمسار النهائي. و`health()` بترجع `api_base` الفعلي اللي بيتنادى.

## 5) إزاي نتأكد إنه شغال

**أ) اختبار الاستقبال:**

```bash
curl -i -X POST 'https://<site>/api/method/eo_bridge.api.webhook' \
  -H 'Content-Type: application/json' \
  -H 'secret: <secret_orders>' \
  -d '{"id":"test-order-1","store_id":"<store>","created_at":"2026-12-23T20:00:00+02:00","cost":100,"shipping_cost":20,"total_cost":120,"status":"pending","full_name":"عميل تجربة","phone":"01000000000","government":"القاهرة","address":"عنوان","payment_method":"cod","cart_items":[]}'
```

المتوقع `202` و`{"result":"queued"}`، وبعد ثواني صف في `EO Webhook Event` (بحالة `quarantined` بسبب `empty_order` في الاختبار ده، وده طبيعي).

**ب) السيكرت:** نفس الطلب بسيكرت غلط ← `401` و`bad_secret`، ومفيش أي صف جديد.
**ج) التكرار:** نفس الطلب تاني ← `200` و`duplicate`.
**د) المزامنة:** اضبط `sync_enabled`، غيّر كمية صنف في ERPNext، واضغط **«زامن دلوقتي»** (أو من الكونسول):

```bash
bench --site <site> execute eo_bridge.stock_sync.push_stock_changes --kwargs '{"force": true}'
bench --site <site> mariadb -e "select item_code, quantity, status, http_status from \`tabEO Stock Sync Log\` order by creation desc limit 5;"
```

**هـ) الأخطاء:** `Error Log` بعنوان `EO Bridge: ...`، و`quarantine_reason` بيقول سبب كل تحجيز.

## 6) إعادة المعالجة

```python
# bench --site <site> console
import frappe
ev = frappe.get_doc("EO Webhook Event", "<name>")
ev.db_set("state", "received"); ev.db_set("attempts", 0); ev.db_set("quarantine_reason", None)
frappe.db.commit()
frappe.enqueue("eo_bridge.tasks.process_event", queue="long", event_name=ev.name)
```

## 7) أسباب التحجيز

| السبب | المعنى |
|---|---|
| `bad_secret` | السيكرت مش مطابق — رفض قبل أي كتابة |
| `wrong_store` | الحدث من متجر تاني |
| `bad_phone` | رقم العميل فاضي أو غير صالح |
| `customer_missing` | العميل مش موجود وإنشاء العملاء مقفول |
| `unmatched_item` | مفيش صنف مطابق للـSKU/taager code |
| `bad_qty` / `empty_order` | كمية صفر أو سالبة / طلب بلا أصناف |
| `total_mismatch` | مجموع السطور مش مطابق لإجمالي إيزي أوردرز |
| `shipping_item_missing` | فيه شحن ومفيش صنف شحن في الإعدادات |
| `illegal_transition` | انتقال حالة غير منطقي |
| `retry_exhausted` | 5 محاولات فاشلة |
| `action_failed:<status>` | خطأ تقني — التفاصيل في Error Log |

## 8) الثغرة اللي لازم تتقال بصراحة

**لو الجهاز اللي شغال عليه ERPNext مقفول، والطلب جه في الوقت ده:**

1. الويب هوك مش هيوصل، فالطلب **بيضيع** — إيزي أوردرز مش بتعيد الإرسال لسيرفر مش راد (مفيش retry موثق عندها).
2. ومزامنة الكميات مش هتشتغل، فالمتجر بيفضل شايف **آخر رقم قديم** للمخزون، وده رقم أعلى من الحقيقة بعد أي بيع.
3. النتيجة: **بيع مزدوج** — العميل بيكمل طلب لقطعة خلصت، ومحدش يعرف غير لما يتصل.

**الحل الوحيد: الجهاز/السيرفر يبقى شغال 24 ساعة.** مفيش حل تاني في التصميم الحالي، ودي حقيقة لازم تتقال لحد ما يبقى فيه سيرفر دايم.

## 9) لو الـscheduler مش شغال

المزامنة وإعادة المحاولات بيعتمدوا على مجدول Frappe. لو مش شغال:

- `EO Bridge Settings` بيظهر بخط أحمر: «المزامنة مفعّلة ومفيش تشغيل من فترة».
- الزرار «زامن دلوقتي» بيفضل شغال (بيعمل enqueue، ومحتاج worker).

التشغيل الصحيح:

```bash
bench --site <site> enable-scheduler
bench --site <site> scheduler status          # لازم يبان enabled
bench start                                    # أو: bench worker + bench schedule
```

لو السيرفر بيستخدم systemd/supervisor، لازم `bench schedule` و`bench worker` يبقوا services دايمة، مش terminal.

## 10) حدود معروفة

- **مفيش جرد طلبات** في EasyOrders Public API: المطابقة بالـID بس، ومحتاجة `reconcile_enabled`.
- **مفيش أحداث** لتعديل طلب أو تغيير سعر أو نفاد مخزون.
- **السيكرت مش توقيع**: هو كل الحماية، والتكرار بيتحل عندنا بمفتاح الحدث.
- **مفيش customer id**: الهوية برقم الهاتف، والتطبيع إجباري.
- **مزامنة الكميات محتاجة `products:update`** — المفتاح الحالي قراءة فقط، فلازم يتضاف صلاحية أو مفتاح جديد. لحد ساعتها المحاولة هتفضل ترجع كل 5 دقايق بـ401 (توقفها بـ`sync_enabled`).
- **التواريخ**: `delivery_date` بيتبعت كـdate صافي (بدون timezone)، لأن MariaDB بيرفض datetime فيه offset في أعمدة Date.
- الكود **مش متجرب على سايت ERPNext حقيقي** أثناء الكتابة.
