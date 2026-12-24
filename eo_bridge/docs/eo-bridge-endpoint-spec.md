<!--
نسخة عامة من مستند المواصفات تُرفق مع الكود.
عنوان السيرفر واسم الشركة استُبدلوا بـ<site> و<company> قبل النشر في ريبو عام.
-->

# eo_bridge — مواصفات استقبال أحداث إيزي أوردرز داخل ERPNext

نسخة 4 · 23 ديسمبر 2026 · ERPNext هو المصدر الوحيد للمخزون، ومزامنة الكميات بقت مجدولة من الإعدادات مع إعادة محاولة كل 5 دقايق.

هذا المستند مواصفات تنفيذ، مش كود. كل ما هو مكتوب "مؤكد" مصدره توثيق إيزي أوردرز الرسمي أو اختبار حقيقي على أكونت إبراهيم بتاريخ 23/12/2026.

**ما تغيّر في نسخة 3 (قرار سيف، 23/12 22:52):**
- **ERPNext هو المصدر الوحيد للمخزون.** المتجر بياخد الأرقام منه ومش بيغيّرها أبدًا.
- الويب هوك **ما بيلامسش مخزون خالص**: لا فاتورة، لا إذن تسليم، لا دفعة. Sales Order مسودة للمراجعة بس.
- **`stock_path` اتشال** من التصميم، و`doc_creation_mode` كمان. أي حالة بتطلب حركة مخزون بقت `needs_review` بسبب واضح، وسيف بيعملها بإيده.
- **قسم جديد 3.5**: مزامنة الكميات ERPNext → EasyOrders كل 15 دقيقة على `PATCH /products/sku/:sku/quantity`.
- قسم 6 بقى فيه ثغرة البيع المزدوج بشكل صريح.

**ما تغيّر في نسخة 4 (23/12 22:55):**
- جدولة المزامنة بقت من الإعدادات: `sync_mode` (`daily` / `interval`)، `sync_hour` (افتراضي 23)، `sync_interval_minutes` (افتراضي 15). مفيش 15 دقيقة ثابتة.
- الفشل بيتعاد **كل 5 دقايق لحد ما ينجح** (نت، جهاز كان مقفول، 401، 429)، مش بكره.
- زرار **«زامن دلوقتي»** في الإعدادات لمزامنة فورية.
- حالة المزامنة بقت ظاهرة: `last_sync_at` (آخر محاولة) و`last_success_at` (آخر نجاح) و`last_error` (سبب آخر فشل).

---

## 0) القرارات

| # | القرار | الحالة |
|---|---|---|
| د1 | مسار المخزون داخل ERPNext | **ملغي** — التطبيق مش بيحرك مخزون أصلًا. ERPNext هو المصدر الوحيد، والحركة بيد الموظف |
| د2 | إنشاء عميل تلقائيًا من رقم الهاتف | **محسوم: نعم**، بشرط رقم صالح مطبع، وبدون تكرار عميل موجود (بحث قبل الإنشاء) |
| د3 | إنشاء Item تلقائيًا | **محسوم: لأ**. أي صنف مش مطابق → `quarantine:unmatched_item` |
| د4 | Sales Order submitted ولا draft | **محسوم: draft** — الإعداد `order_submit_mode` باقي (افتراضي `draft`)، والترحيل مش بيعمل أي حركة مخزون |
| د5 | الإلغاء والاسترجاع | **محسوم: يدوي بالكامل**. مفيش أي إلغاء أو إشعار دائن تلقائي |
| د6 | اسم الـapp والمسار | **محسوم: `eo_bridge`** والمسار `https://<site>/api/method/eo_bridge.api.webhook` — ممنوع يتغير (الويب هوكين شغالين عليه) |
| د7 | الشركة والمخزن | **محسوم: شركة `<company>`** + المخزن الافتراضي بتاعها (يتحدد مرة في الإعدادات ويبقى قابل للتعديل) |

---

## 1) مواصفات الـendpoint

### 1.1 المسار والطريقة

- المسار: `POST /api/method/eo_bridge.api.webhook`
- في ERPNext: دالة `webhook()` في `eo_bridge/api.py` بـ`@frappe.whitelist(allow_guest=True, methods=["POST"])`.
- `allow_guest=True` **إلزامي**: إيزي أوردرز مش بتبعت أي توثيق Frappe، التوثيق الوحيد هو هيدر `secret`.
- ممنوع تسجيله كـ`GET` أو قبول `GET` (نفس المسار بـGET يرد 405).
- المسار الحالي متسجل فعليًا في ويب هوكين على أكونت إبراهيم (orders + order-status-update) — أي تغيير في المسار لازم يتزامن مع تحديث الاتنين.

### 1.2 التحقق من الهيدر `secret`

إيزي أوردرز بتبعت هيدر اسمه `secret` بقيمة نصية عشوائية (base64) اتولدت وقت إنشاء الويب هوك. مفيش HMAC، مفيش توقيع، مفيش timestamp. مثال من التوثيق:

```
POST /receive
Content-Type: application/json
secret: GENERATED_SECRET
```

قواعد التنفيذ:

1. الهيدر اسمه بالحرف `secret` (lowercase). في Frappe: `frappe.local.request.headers.get("secret")`.
2. كل ويب هوك ليه secret مستقل. عندنا اتنين، فالإعدادات بتخزن **اتنين**: `secret_orders` و`secret_status`.
3. المقارنة بـ`hmac.compare_digest` على القيمتين، مش `==`، ومش بعد أي تحويل.
4. لو مفيش تطابق: رد `401` فورًا، وسجّل محاولة مرفوضة (بدون تخزين الـpayload كامل، بس hash + IP + الوقت) في سجل منفصل. متعملش أي كتابة على سجلات الأعمال.
5. الـsecrets تتخزن في حقول من نوع `Password` في DocType إعدادات (مشفرة في قاعدة البيانات)، ومتظهرش في أي لوج أو استجابة API.
6. تحقق من `EO Bridge Settings.enabled` قبل أي حاجة: لو الـapp متوقف، رد `503`.

**حدود هذا التحقق (لازم تتقال بصراحة):** الـsecret بيثبت إن الطلب جاي من إيزي أوردرز، بس مش بيثبت إنه مش مكرر ومش بيمنع حد تاني عنده الـsecret. عشان كده منع التكرار (القسم 2) هو خط الدفاع الحقيقي.

### 1.3 شكل الطلب — الحدث الأول: طلب جديد (`orders`)

`Content-Type: application/json`. الحقول كما في التوثيق الرسمي:

| الحقل | النوع | ملاحظات |
|---|---|---|
| `id` | UUID | معرّف الطلب في إيزي أوردرز — ده مفتاح الربط |
| `updated_at` / `created_at` | ISO 8601 مع offset (+02:00) | التوقيت بتوقيت مصر |
| `store_id` | UUID | لازم يطابق المتجر المسجل في الإعدادات، وإلا يتحجز |
| `cost` | number | مجموع أسعار المنتجات |
| `shipping_cost` | number | مصاريف الشحن |
| `total_cost` | number | الإجمالي |
| `status` | string | حالة الطلب وقت الإنشاء، غالبًا `pending` |
| `full_name` | string | اسم العميل |
| `phone` | string | **الهوية الحقيقية للعميل** (مفيش customer id) |
| `government` | string | المحافظة/المنطقة |
| `address` | string | العنوان النصي |
| `payment_method` | string | مثال: `cod`. القيم المتاحة مش موثقة بالكامل |
| `cart_items[]` | array | سطور الطلب |

كل عنصر في `cart_items`:

| الحقل | ملاحظات |
|---|---|
| `id` | معرّف سطر السلة |
| `product_id` | معرّف المنتج |
| `variant_id` | قد يكون غير موجود لو المنتج بدون variants |
| `price` | سعر الوحدة اللي العميل دفعه فعلًا |
| `quantity` | الكمية |
| `product` | كائن: `id, name, price, sku, taager_code, drop_shipping_provider, created_at, updated_at, store_id` |
| `variant` | كائن اختياري: `id, product_id, price, sale_price, quantity, taager_code, variation_props[]` |
| `variant.variation_props[]` | `variation` (color/size…) و`variation_prop` (القيمة) |

ملاحظات مهمة:
- `variant.quantity` هو رصيد إيزي أوردرز وقت الإرسال، مش كمية الطلب.
- الـ`sku` في `product` مش مضمون فريد بين المنتجات المختلفة (التوثيق بيقول "you can set in creating product").
- `variant.taager_code` هو الأدق لتحديد الـvariant، و`product.sku` أو `product.taager_code` للمنتج بدون variants.

### 1.4 شكل الطلب — الحدث الثاني: تغيير حالة (`order-status-update`)

| الحقل | ملاحظات |
|---|---|
| `event_type` | القيمة الحرفية `order-status-update` |
| `order_id` | معرّف الطلب |
| `old_status` | الحالة السابقة |
| `new_status` | الحالة الجديدة |
| `payment_ref_id` | رقم مرجع الدفع إن وُجد، وإلا غائب |

**قيود مؤكدة:** الـpayload ده **مفيهوش** `store_id`، ولا `updated_at`، ولا event id، ولا رقم الطلب الكامل. يعني:
- مفيش طريقة نفرّق بين حدثين متطابقين بالبصمة وحدها (نفس `order_id` ونفس `old_status`/`new_status` ممكن يتكرروا شرعيًا مع الوقت).
- أي بيانات العميل أو الأصناف لازم تتجاب بـ`GET /external-apps/orders/:id`.

### 1.5 شكل الرد

الرد دايمًا JSON، ومهما كانت النتيجة **من غير أي تفاصيل داخلية** (مفيش stack trace، مفيش أسماء DocTypes، مفيش IDs داخلية):

```json
{"ok": true, "event": "orders", "order_id": "<uuid>", "result": "processed"}
```

قيم `result`: `processed` | `duplicate` | `queued` | `quarantined`.

| الحالة | كود HTTP | متى |
|---|---|---|
| `processed` | 200 | الحدث اتسجل واتحول لسجل ERPNext (أو المعالجة اتصفت في نفس الطلب) |
| `duplicate` | 200 | الحدث مكرر ومعروف — **متعملش أي حاجة** |
| `queued` | 202 | الحدث اتسجل في الجدول بس المعالجة اتصفت في الخلفية |
| `quarantined` | 200 | اتسجل بس مش هيتم تحويله (سبب في القسم 4) |
| secret غلط | 401 | — |
| JSON غير صالح / حقول إلزامية ناقصة | 400 | — |
| الـapp متوقف | 503 | — |
| خطأ داخلي غير متوقع | 500 | يُعاد المحاولة عليه |

قاعدة مقصودة: **أي حدث اتخزن بنجاح بيرد 2xx**، حتى لو اتحجز للفحص اليدوي. السبب إن أي رد غير 2xx معناه "إعادة إرسال" من إيزي أوردرز، وإحنا عايزين نتحكم في إعادة المحاولة بنفسنا مش نخليها تلف في حلقة.

### 1.6 الأداء والتعامل مع الحمل

- الـendpoint يرد في أسرع وقت: تحقق → تخزين الحدث الخام → `enqueue` معالجة → رد.
- ممنوع أي نداء HTTP خارجي (زي `GET /orders/:id`) جوه دورة الطلب المتزامنة؛ كل النداءات الخارجية في الـbackground job.
- حد إيزي أوردرز: 40 طلب/دقيقة لكل مفتاح — ده على المفتاح بتاعنا إحنا، فالـreconciliation لازم يتحكم في معدله (نوم بين النداءات، وطابور).
- حجم الـpayload مش موثق؛ خزّن الخام كـ`Long Text` وحدد سقف 1 MB (أكبر من كده → 413).
- سلوك إعادة الإرسال من إيزي أوردرز **غير موثق**؛ افترض at-least-once وابنِ على كده.

---

## 2) جدول استقبال الأحداث

### 2.1 DocType: `EO Webhook Event`

| الحقل | النوع | الغرض |
|---|---|---|
| `event_key` | Data، **unique index** | بصمة الحدث — أساس منع التكرار |
| `event_type` | Select: `orders` / `order-status-update` | نوع الحدث |
| `eo_order_id` | Data، index | معرّف الطلب |
| `store_id` | Data | من الـpayload (فاضي في حدث الحالة) |
| `old_status` / `new_status` | Data | لحدث الحالة |
| `payload` | Long Text | الجسم الخام بالحرف |
| `payload_hash` | Data، index | sha256 للجسم الخام |
| `received_at` | Datetime | وقت الاستقبال على السيرفر |
| `secret_ok` | Check | نتيجة التحقق (لو اتخزن مرفوض يبقى 0) |
| `state` | Select: `received` / `processing` / `processed` / `duplicate` / `quarantined` / `failed` | حالة المعالجة |
| `attempts` | Int | عدد محاولات المعالجة |
| `next_retry_at` | Datetime | للطابور |
| `error` | Small Text | آخر خطأ (بدون أسرار) |
| `quarantine_reason` | Data | كود السبب (القسم 4) |
| `linked_doctype` / `linked_name` | Data | المستند اللي اتولد في ERPNext |
| `processed_at` | Datetime | — |

### 2.2 المفتاح الفريد وقواعد منع التكرار

`event_key` مش hash بسيط، لأن حدث الحالة مفيهوش معرّف. القاعدة:

- حدث `orders`: `event_key = "orders:" + id` — الطلب الواحد ليه حدث إنشاء واحد للأبد. أي إعادة إرسال = `duplicate`.
- حدث `order-status-update`: `event_key = "status:" + order_id + ":" + old_status + "->" + new_status + ":" + sha1(payload)[0:8]`
  ثم عند المعالجة:
  - لو نفس `event_key` موجود بالفعل **و**الحالة المسجلة عندنا للطلب (`EO Order Link.status`) بتساوي `new_status` → `duplicate`، متعملش حاجة.
  - لو نفس `event_key` موجود **بس**الحالة المسجلة مختلفة → كمّل المعالجة (انتقال شرعي متكرر بمرور الوقت).
  - لو `new_status` بيساوي الحالة المسجلة بالفعل → `duplicate` بغض النظر عن المفتاح (no-op).

### 2.3 إعادة الإرسال والطابور

- كل حدث بيتخزن **قبل** أي معالجة، في `frappe.db.commit()` مستقل. لو المعالجة وقعت بعد كده، الحدث موجود ومش ضايع.
- `state=failed` مع `attempts < 5` → إعادة محاولة بـbackoff (1، 5، 15، 60، 240 دقيقة) عبر `scheduler_events` أو job مجدول.
- بعد 5 محاولات → `quarantined` + `quarantine_reason=retry_exhausted`.
- ترتيب المعالجة: الأحداث بتتعالج بترتيب `received_at` لنفس `eo_order_id`، عشان حدث "delivered" ميجيش قبل "in_delivery" في التنفيذ.
- إعادة تشغيل يدوية: زر/دالة `eo_bridge.api.replay(event_key)` تعيد المعالجة من الـpayload المخزون، بدون أي نداء لإيزي أوردرز لو البيانات كفاية.

### 2.4 التنظيف

- احتفظ بالـpayload الخام 90 يوم، وبعدها احتفظ بالـmetadata بس (المفتاح، النوع، النتيجة، الوقت).
- جدول الأحداث المرفوضة أمنيًا (secret غلط) 30 يوم.

---

## 3) خطة التحويل لسجلات ERPNext

### 3.1 جدول الربط: DocType `EO Order Link`

صف واحد لكل طلب إيزي أوردرز:

| الحقل | الغرض |
|---|---|
| `eo_order_id` (unique) | معرّف الطلب في إيزي أوردرز |
| `status` | آخر حالة معروفة (من الـ14) |
| `customer` | Link → Customer |
| `sales_order` / `sales_invoice` / `delivery_note` / `payment_entry` | المستندات المتولدة |
| `total_cost` / `shipping_cost` / `paid_amount` | للمطابقة |
| `last_event_at` | آخر حدث مطبق |
| `needs_review` + `review_reason` | للفحص اليدوي |

ده الجدول اللي بيمنع تكرار الأوردرات، وبيتحكم في انتقالات الحالة، وبيتحسب منه الفروق.

### 3.2 طلب جديد → Sales Order

الخطوات بالترتيب، وكلها في transaction واحد (نقطة حفظ واحدة؛ أي فشل = تراجع كامل، مفيش "نص أوردر"):

1. **تحقق من المتجر:** `store_id` يطابق `EO Bridge Settings.eo_store_id`، وإلا `quarantine:wrong_store`.
2. **تحقق من التكرار:** لو `EO Order Link` فيه `eo_order_id` → `duplicate` وخلاص.
3. **العميل:**
   - طبّع الرقم (شيل المسافات والرموز، حوّل `01xxxxxxxxx` لصيغة موحدة `+20…`).
   - دوّر على `Customer` بـ`mobile_no` أو حقل `custom_eo_phone`؛ لو لقيت، استخدمه.
   - لو مش موجود وقرار د2 = نعم: أنشئ `Customer` باسم `full_name` (لو فاضي: `عميل إيزي أوردرز - <آخر 4 أرقام>`)، `customer_group` و`territory` من الإعدادات، `mobile_no` = الرقم المطبع.
   - أنشئ `Address` مربوطة بالعميل من `government` + `address`.
   - رقم غير صالح أو فاضي → `quarantine:bad_phone`.
4. **الأصناف:** لكل `cart_items[]`:
   - حدد كود الصنف بالترتيب: `variant.taager_code` → `product.sku` → `product.taager_code` → بحث في جدول ربط SKU مخصص.
   - لو مفيش تطابق: `quarantine:unmatched_item` (قرار د3: ممنوع إنشاء Item تلقائي).
   - `qty` = `quantity`، `rate` = `price` (السعر اللي العميل دفعه، مش سعر قائمة الأسعار).
   - لو `qty <= 0` → `quarantine:bad_qty`.
5. **الشحن:** `shipping_cost > 0` → سطر خدمة "Shipping" (`item_code` من الإعدادات) بسعر `shipping_cost`. لو صفر، مفيش سطر.
6. **مطابقة الإجمالي:** `sum(price*qty) + shipping_cost` لازم يساوي `total_cost` (سماحية 0.01). عدم التطابق → `quarantine:total_mismatch` مع تسجيل الفرق. السبب: أي فرق هنا معناه إن اللي اتحسب مش اللي اتدفع.
7. **رأس الأوردر:** `company`, `warehouse`, `currency` (من الإعدادات، افتراضي EGP), `delivery_date` = `created_at` + مدة التسليم من الإعدادات, `customer`, `po_no` = `id` (مرجع إيزي أوردرز)، وحقل مخصص `custom_eo_order_id`.
8. **الحفظ:** حسب `order_submit_mode`:
   - `draft` (الافتراضي في المرحلة الأولى): المستند `docstatus=0` + `needs_review=1` عشان حد يراجعه ويرحّله بنفسه.
   - `auto` (بعد البوابة في 3.7): المستند `docstatus=1`.
   في الحالتين `custom_eo_status=pending`.
9. **التسجيل:** صف في `EO Order Link` بالحالة `pending` وربط `sales_order`.
10. **الأثر العكسي:** لو أي خطوة فشلت، تراجع كامل، الحدث يبقى `failed` ومش بيتولد أي مستند نص.

### 3.2.1 أوضاع التشغيل

| الإعداد | القيم | الافتراضي | معناه |
|---|---|---|---|
| `order_submit_mode` | `draft` / `auto` | `draft` | هل الـSales Order بيتحفظ draft ولا submitted (الترحيل مش بيحرك مخزون) |
| `auto_customer` | مفعّل / متوقف | مفعّل (د2) | إنشاء عميل جديد بالهاتف |
| `auto_item` | مفعّل / متوقف | **متوقف (د3)** | إنشاء أصناف — يفضل متوقف |
| `auto_cancel_refund` | مفعّل / متوقف | **متوقف (د5)** | ممنوع يتفتح في المرحلة الأولى |
| `sync_enabled` | مفعّل / متوقف | **متوقف** | دفع كميات المخزون للمتجر |
| `sync_interval_minutes` | رقم | 15 | دورية الدفع |
| `sync_max_per_run` | رقم | 30 | سقف الدفعات في التشغيل الواحد (حد الـAPI 40/دقيقة) |

سلوك المرحلة الأولى بالتفصيل:

1. **طلب جديد** → Sales Order draft + `needs_review=1` بسبب `submit_pending`. مفيش فاتورة، مفيش مخزون، مفيش دفعة.
2. **أي تغيير حالة** → يتكتب في `custom_eo_status` و`EO Order Link.status` بس. الحدث يتسجل `processed`. مفيش أي مستند جديد.
3. **الحالات اللي بتحتاج فلوس أو مخزون** بتضيف `needs_review=1` + `review_reason` بيقول المطلوب بالظبط (`invoice_pending`, `stock_action_pending`, `cancel_pending`, `return_pending`, `refund_review`, `payment_review`).
4. **مفيش أي ترحيل تلقائي للمستندات، ومفيش أي `cancel()` أو `submit()` بيحرك مخزون.**
5. **المخزون اتجاه واحد**: من ERPNext للمتجر (قسم 3.5). التطبيق لا يقرأ كميات من إيزي أوردرز ولا يكتبها في ERPNext.
6. **المراجعة**: فلتر واحد على `EO Order Link` بـ`needs_review=1`.

### 3.3 تغيير الحالة → 14 حالة

**التطبيق مبيعملش أي مستند ومش بيحرك أي مخزون.** كل حالة بتتسجل، ولو ليها أثر مالي أو مخزني بتتعلّم للمراجعة بسبب واضح، والتنفيذ بإيد الموظف في ERPNext.

| حالة إيزي أوردرز | المعنى | الإجراء في التطبيق | سبب المراجعة |
|---|---|---|---|
| `pending` | اتسجل لسه | لو الطلب مش موجود عندنا: `GET /orders/:id` ومسار 3.2 | — |
| `confirmed` | اتأكد | تسجيل الحالة | — |
| `pending_payment` | مستني دفع | تسجيل الحالة | — |
| `paid` | اتدفع | تسجيل الحالة | `invoice_pending` |
| `paid_failed` | الدفع فشل | تسجيل الحالة | `payment_review` |
| `processing` | بيتجهز | تسجيل الحالة | `stock_action_pending` |
| `waiting_for_pickup` | مستني الاستلام | تسجيل الحالة | `stock_action_pending` |
| `in_delivery` | في الطريق | تسجيل الحالة | `stock_action_pending` |
| `delivered` | اتسلم | تسجيل الحالة | `invoice_pending` |
| `canceled` | اتلغى | تسجيل الحالة | `cancel_pending` |
| `returning_from_delivery` | بيرجع | تسجيل الحالة | `return_pending` |
| `request_refund` | طلب استرجاع | تسجيل الحالة | `refund_review` |
| `refund_in_progress` | الاسترجاع جاري | تسجيل الحالة | `refund_review` |
| `refunded` | اترجع | تسجيل الحالة | `refund_review` |

**قواعد ثابتة في كل الانتقالات:**
- الانتقالات بتتحقق قبل التطبيق: من `delivered` ممنوع الرجوع لـ`pending`؛ من `canceled` ممنوع الرجوع لـ`confirmed`. أي انتقال غير منطقي → `quarantine:illegal_transition` بدون أي تعديل.
- الحالة بتتكتب في `custom_eo_status` على الـSales Order و`EO Order Link.status`. لو اختلفوا → `needs_review`.
- لو الحدث جاي لطلب مش موجود عندنا → `GET /orders/:id` في الخلفية، والحدث يرجع للمحاولة بـbackoff. لو المتجر مش مفعّل أو النداء فشل، الحدث يفضل `failed` ويتعاد، مش يتشال.

### 3.4 الدفع

- التطبيق **لا ينشئ Payment Entry ولا فاتورة**. بيسجل `payment_method` و`payment_ref_id` (لما يجي) في `EO Order Link`، والحالة `paid` بترفع `invoice_pending` للموظف.
- `payment_method` مش موثق بقائمة مقفولة. الخريطة في الإعدادات (`payment_method_map`) بتستخدم في حاجة واحدة: تحديد إن كانت الطريقة "دفع عند الاستلام" ولا لأ، عشان التقارير والمراجعة.
- أي فرق بين المدفوع والإجمالي مش بيتحسب هنا أصلًا، لأن مفيش مستند مالي بيتولد.

### 3.5 المخزون — اتجاه واحد: ERPNext ← EasyOrders

**ERPNext هو المصدر الوحيد لكمية المخزون.** المتجر بياخد الرقم منه، ومش بيغيّره أبدًا. مفيش أي مسار بيدخل كميات من إيزي أوردرز لـERPNext، ومفيش أي مستند بيتولد من الويب هوك بيحرك مخزون.

**Job: `eo_bridge.stock_sync.push_stock_changes`** — بيتنادى من cron كل 5 دقايق، وهو اللي بيقرر لو الدفعة مستحقة:

| `sync_mode` | متى تشتغل |
|---|---|
| `daily` (افتراضي) | مرة في اليوم عند `sync_hour` (افتراضي **23**) بتوقيت السيرفر. لو الساعة عدّت والجهاز كان مقفول، أول tick بعد ما يقوم بيزامن (catch-up) |
| `interval` | كل `sync_interval_minutes` (افتراضي 15) من آخر محاولة |

**إعادة المحاولة:** أي صنف فشل بياخد `next_retry_at = now + 5 دقايق`، والـtick بيرجع يحاوله كل 5 دقايق **لحد ما ينجح** (نت قطع، جهاز كان مقفول، 401، 429). مفيش سقف محاولات ولا انتظار لليوم التالي؛ الإيقاف الوحيد هو `sync_enabled = 0`.

**زرار «زامن دلوقتي»**: بينادي `eo_bridge.stock_sync.sync_now` (System Manager / Stock Manager) اللي بيعمل enqueue لدفعة بـ`force=True` بتتجاهل الجدولة.

**حالة المزامنة في الإعدادات:** `last_sync_at` (آخر محاولة)، `last_success_at` (آخر دفعة نجحت بالكامل)، `last_error` (سبب آخر فشل، مثل `HTTP 401: ...`).

1. **مين بيتزامن:** أصناف ERPNext اللي عليها كود إيزي أوردرز (`custom_eo_sku`، أو `custom_eo_product_taager_code` + `custom_eo_variant_taager_code`). الأصناف بدون كود مش بتتزامن ومش بتظهر في القائمة.
2. **الكمية المصدر:** `Bin.actual_qty` للصنف في `warehouse` المحدد في الإعدادات. مفيش Bin = صفر.
3. **بس اللي اتغير:** بيتقارن بالكمية اللي اتقالت للمتجر آخر مرة بنجاح (`EO Stock Sync Item.last_pushed_qty`). لو متساوية → مفيش نداء. لو المحاولة الأخيرة فشلت → يعاد بغض النظر.
4. **المسار (مؤكد من التوثيق):**
   - `PATCH /api/v1/external-apps/products/sku/:sku/quantity`
   - `PATCH /api/v1/external-apps/products/variants/:product_taager_code/:variant_taager_code/quantity`
   - الجسم: `{"quantity": N}` و`N >= 0`. الـvariant بيفضل على الـsku لو الاتنين موجودين.
5. **الصلاحية:** `products:update` على المفتاح. **المفتاح الحالي قراءة فقط**، فلازم يتضاف في خطوة منفصلة بعد تفعيل المتجر — لحد ساعتها المزامنة هتفشل بـ401/403 وده متوقع.
6. **حد المعدل:** 40 طلب/دقيقة لكل مفتاح. التطبيق بيفصل ثانيتين بين كل نداء، وبيسقّف `sync_max_per_run` (افتراضي 30). لو رجع 429 بيوقف التشغيل الحالي ويعيد في اللي بعده.
7. **السجل:** كل محاولة (نجحت أو فشلت) صف في `EO Stock Sync Log`: الصنف، الكود، الكمية القديمة والجديدة، المسار، كود HTTP، الرد، الوقت.
8. **الفشل:** إعادة كل 5 دقايق لحد النجاح، مع `last_status=failed` و`last_error` و`attempts` على الصنف، و`last_error` على مستوى الإعدادات. **`last_error` بيتمسح بس لما كل الأصناف المعلّقة تنجح**؛ دفعة مفيش فيها حاجة مستحقة مبتلمسش `last_error` ولا `last_success_at`، والفورم بيعرض عدد الأصناف المستنية إعادة.
9. **الحالة:** `EO Stock Sync Item` صف لكل صنف: آخر كمية متدفوعة، آخر حالة، عدد المحاولات، موعد المحاولة القادمة.

### 3.6 إعدادات `EO Bridge Settings` (Single DocType)

`enabled` · `eo_store_id` · `eo_api_key` (Password) · `secret_orders` (Password) · `secret_status` (Password) · `company` = `<company>` · `warehouse` = المخزن الافتراضي لشركة `<company>` · `customer_group` · `territory_default` · `shipping_item` · `delivery_lead_days` · `payment_method_map` (Table) · `max_retries` · `retention_days` · `reconcile_enabled` · وأوضاع التشغيل من 3.2.1: `order_submit_mode` (`draft`) · `auto_customer` (مفعّل) · `auto_item` (متوقف) · `auto_cancel_refund` (متوقف) · `sync_enabled` (متوقف) · `sync_mode` (`daily`) · `sync_hour` (23) · `sync_interval_minutes` (15) · `sync_max_per_run` (30) · `sync_now` (زرار) · `last_sync_at` · `last_success_at` · `last_error`.

مفيش `stock_path` ولا `doc_creation_mode`: التطبيق مش بينشئ مستندات ولا بيحرك مخزون، فمفيش إعداد بيهم.

القيم الافتراضية دي هي القيم اللي هيتفتح بيها الـapp أول مرة، وكلها قابلة للتغيير من الإعدادات بدون نشر كود.

---

### 3.7 بوابة الترحيل التلقائي

الهدف: أول 20 أوردر حقيقي يتراجعوا بالعين، وبعدها `order_submit_mode = auto`. الترحيل مش بيحرك مخزون ولا بينشئ مستندات، فالخطر هنا إداري بس.

1. **العدّاد**: عدد الأوردرات اللي اتراجعت (`needs_review` اتحول لـ0 بعد ترحيل يدوي) من `EO Order Link`.
2. **شرط الفتح**: 20 أوردر متراجع + صفر `quarantine` مفتوح من نوع `unmatched_item` أو `total_mismatch`.
3. **الفتح تدريجي**: `order_submit_mode=auto` الأول. مزامنة الكميات (`sync_enabled`) بتتفتح بقرار مستقل بعد إضافة صلاحية `products:update`.
4. **مفيش فتح تلقائي**: التطبيق بيعرض الحالة، والقرار بشري.
5. **الرجوع للخلف**: رجوع `draft` أو إيقاف المزامنة بإعداد واحد، من غير أي migration.

---

## 4) حالات ترفض أو تتحجز للفحص اليدوي

### 4.1 ترفض قبل أي كتابة (رد 4xx/401، مفيش تخزين payload)

| السبب | الكود | الرد |
|---|---|---|
| secret غلط أو ناقص | `bad_secret` | 401 |
| الـapp متوقف | `disabled` | 503 |
| JSON غير صالح | `bad_json` | 400 |
| `id`/`order_id` ناقص | `missing_id` | 400 |
| payload أكبر من 1 MB | `too_large` | 413 |

### 4.2 تتحجز للفحص اليدوي (`quarantined`، رد 200، البيانات محفوظة)

| السبب | يعني إيه | التصرف المقترح |
|---|---|---|
| `wrong_store` | `store_id` مش بتاعنا | تجاهل + تنبيه (احتمال ويب هوك على متجر تاني) |
| `unmatched_item` | مفيش Item مطابق للـSKU/taager | ربط يدوي أو إضافة Item، بعدها replay |
| `bad_qty` | كمية صفر أو سالبة | مراجعة مع إيزي أوردرز |
| `total_mismatch` | مجموع السطور ≠ `total_cost` | مراجعة السعر |
| `bad_phone` | رقم العميل فاضي/غير صالح | مراجعة يدوية |
| `illegal_transition` | انتقال حالة غير منطقي | مراجعة |
| `order_not_found_remote` | `GET /orders/:id` رجع 404 | مراجعة (الطلب اتشال من إيزي أوردرز؟) |
| `retry_exhausted` | 5 محاولات فاشلة | مراجعة تقنية |
| `currency_mismatch` | عملة الطلب ≠ عملة الشركة | مراجعة |
| `unknown_payment_method` | طريقة دفع مش في الخريطة | إضافة للخريطة ثم replay |

### 4.3 مشاكل مستبعدة لأن إيزي أوردرز مش بتبعتلها حدث أصلًا

مفيش أحداث لتعديل طلب بعد إنشائه، ولا لحذف طلب، ولا لتغيير منتج أو سعر، ولا لنفاد مخزون. يعني:

- أي تعديل على طلب بعد الإنشاء مش هيوصل — لازم **reconciliation بالـID**: قائمة IDs من `EO Order Link` + نداء `GET /orders/:id` بمعدل محترم (40/دقيقة سقف) ومقارنة.
- **مفيش endpoint لجرد الطلبات** في EasyOrders Public API (مؤكد بالاختبار: `/external-apps/orders` → 404، الموجود `orders/:id` و`by-short-id` بس). فالمطابقة لازم تكون IDs معروفة عندنا، مش سحب قائمة.
- تغييرات المنتجات والأسعار: `GET /external-apps/products` (بصلاحية `products:read`) للمقارنة الدورية فقط.

---

## 5) ملاحظات تنفيذ للباني (Frappe)

1. **`allow_guest=True`** على الدالة فقط، ومفيش أي دالة تانية في الـapp مفتوحة للضيف.
2. **`frappe.local.request.headers`** لقراءة الـ`secret`؛ متعتمدش على `frappe.form_dict`.
3. **`frappe.db.savepoint()`** حول المعالجة، و`commit` بعد التخزين الخام وقبل الـenqueue.
4. **ممنوع `frappe.throw`** في مسار الـwebhook؛ الأخطاء تتسجل وترد ردود JSON منضبطة (500 بدون تفاصيل).
5. **`frappe.enqueue(..., queue="long", timeout=600)`** للمعالجة، مع `deduplicate=True` بمفتاح `event_key` عشان مايتشغلش مرتين.
6. **`Customer.mobile_no`** مش فريد في ERPNext بشكل افتراضي — البحث لازم يكون بالحقل المطبع + فحص التكرار قبل الإنشاء.
7. **إلغاء مستند submitted** بيفشل لو ليه مستندات تابعة submitted — التعامل في القسم 4.2.
8. **السجلات:** كل تغيير على `EO Order Link` يتكتب في comment على المستند، عشان يكون فيه أثر بشري مقروء.
9. **الاختبارات:** 
   - نفس الـpayload مرتين → `duplicate` مرة واحدة بس.
   - payload بترتيب مختلف لنفس الحقول → نفس `event_key`.
   - secret غلط → 401 ومفيش أي مستند.
   - طلب بأصناف مش مطابقة → مفيش Sales Order نص.
   - حدث حالة لطلب مش موجود → `failed` + إعادة بـbackoff، ومش بيضيع.
10. **حدود الأداء:** 40 نداء/دقيقة خارجي؛ كل نداء خارجي في الطابور؛ ممنوع أي حلقة `sleep` جوه طلب الويب.
11. **ممنوع أي حركة مخزون في الكود**، وممنوع أي `submit()` لمستند بيأثر على المخزون أو الحسابات. التطبيق بيسجل ويعلم للمراجعة، وبس.
12. **حقل الحالة على المستند**: `custom_eo_status` (Data) + `custom_eo_order_id` (Data، index) على Sales Order.
13. **حقول ربط الأصناف**: `custom_eo_sku`، `custom_eo_product_taager_code`، `custom_eo_variant_taager_code` على Item — بتتعبي تلقائيًا من أول طلب مطابق، وهي مفتاح مزامنة الكميات.
14. **مزامنة الكميات**: `PATCH` مش `PUT` (مؤكد من التوثيق)، جسم `{"quantity": N}`، و`N` مش أقل من صفر.
15. **التواريخ**: أي حقل من نوع Date بياخد `.date()` صافي — تواريخ إيزي أوردرز بتيجي بـoffset (`+02:00`)، وMariaDB بيرفض datetime فيه offset في أعمدة Date (`Incorrect datetime value`). التواريخ اللي بتتخزن Datetime كلها من `now_datetime()` بتوقيت السيرفر.
16. **الحقول المخصصة**: بتتعمل من `after_install` **و**`after_migrate` — لأن `install-app` على app مثبت بالفعل مش بينادي `after_install`، والحقول ممكن تضيع بعد restore.
17. **الـbackground jobs**: كل نقطة دخول (`process_event`، `push_stock_changes`، والجلب والمطابقة والتنظيف) بتضبط `frappe.set_user("Administrator")` في أولها — الـjob بياخد مستخدم اللي عمل enqueue، والويب هوك guest، فـ`item.check_permission()` بيرمي PermissionError من غيرها.

---

## 6) مخاطر معروفة ومفتوحة

0. **ثغرة البيع المزدوج (الأهم):** لو الجهاز مقفول وطلب جه في الوقت ده، الويب هوك مش بيوصل فالطلب **بيضيع** (إيزي أوردرز مش بتعيد الإرسال لسيرفر مش راد)، ومزامنة الكميات مش بتشتغل فالمتجر بيفضل شايف رقم مخزون قديم أعلى من الحقيقة → ممكن تبيع نفس القطعة مرتين. **الحل الوحيد: سيرفر شغال 24 ساعة.**
1. **المتجر مش مفعّل** (`400 Store not active or has over due` على كل endpoint). لحد شحن المحفظة مفيش بيانات حقيقية، وكل الأحداث اللي هتتبعت مش هتتحول لأوردرات كاملة — بس هتتخزن.
2. **الويب هوك بيشاور على لابتوب سيف** (عنوان الجهاز/السيرفر). أي حدث واللابتوب مقفول = ضايع للأبد (مفيش إعادة إرسال موثقة من إيزي أوردرز). الحل: سيرفر شغال 24 ساعة، ولحد ساعتها الاعتماد على الـreconciliation بالـID.
3. **الـendpoint لسه مش موجود**، فالويب هوكين المفعّلين دلوقتي بيرجعوا 404 من ERPNext.
4. **مفيش توقيع HMAC ولا timestamp** — الـsecret هو كل الحماية، والتكرار بيتحل عندنا.
5. **مفيش customer id** — الهوية بالهاتف، وأي اختلاف في التنسيق بيعمل عميل جديد لو التطبيع مش دقيق.
6. **مفيش حدث لتعديل الطلب** — التعديلات بتتكتشف بالـreconciliation بس.
7. **مزامنة الكميات لسه مش شغالة فعليًا**: المفتاح الحالي `products:read` بس، فالتطبيق هيرجع 401/403 لحد ما تتضاف `products:update` بعد التفعيل.
