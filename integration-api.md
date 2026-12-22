# ربط موقع خارجي بـ ERPNext — مرجع كامل للمبرمج

**النسخ المستهدفة:** frappe `15.132.0` / erpnext `15.129.3`
**المستند ده مبني على السورس الرسمي للنسخ دي بالظبط** (tags: `frappe/v15.132.0`, `erpnext/v15.129.3` على GitHub)، مش على ذاكرة أو على نسخة تانية.

> **الأمثلة دي مبنية على السورس الرسمي للنسخة، ولسه محتاجة تتأكد على جهازك بالسكربت اللي في آخر المستند.**

اقرأ السكربت اللي في القسم ١١ الأول وشغّله على الـbench بتاعك قبل ما تبني أي حاجة. هو بيطلّع الردود الحقيقية من السيرفر بتاعك، واللي هيقولك إن كان فيه حاجة هنا اختلفت عندك.

**المصادر اللي المستند ده اتبنى عليها** (كلها على نفس الـtags):

| الملف | إيه اللي أخدناه منه |
|---|---|
| `frappe/api/v1.py` | شكل الـREST endpoints (`/api/resource/...`) والـHTTP methods |
| `frappe/api/__init__.py` | إن الرد بيرجع جوه `{"data": ...}` |
| `frappe/client.py` | الميثودز المسموحة (`get_list`, `insert`, `submit`, `cancel` ...) |
| `frappe/auth.py` | الـ`Authorization: token key:secret` والـBasic |
| `frappe/utils/response.py` + `frappe/app.py` + `frappe/exceptions.py` | شكل رسالة الخطأ وأكواد الـHTTP |
| `frappe/integrations/doctype/webhook/*` | الـWebhooks والتوقيع (signature) وإعادة المحاولة |
| `frappe/model/document.py` | إن `docstatus` بيتحوّل لـsubmit/cancel |
| `erpnext/selling/doctype/sales_order/sales_order.json` | حقول Sales Order |
| `erpnext/selling/doctype/sales_order_item/sales_order_item.json` | حقول بنود الأوردر |
| `erpnext/stock/doctype/item/item.json` | حقول Item |
| `erpnext/stock/doctype/item_price/item_price.json` | حقول Item Price + صلاحياته |
| `erpnext/stock/doctype/bin/bin.json` + `bin.py` | المخزون ومعادلة Projected Qty |
| `erpnext/selling/doctype/customer/customer.json` | حقول Customer |
| `erpnext/controllers/accounts_controller.py` + `selling_controller.py` | اللي ERPNext بيحسبه لوحده وقت الحفظ |
| `erpnext/stock/utils.py` | `get_stock_balance` (method مسموح) |

**مين يقرأ المستند:** مبرمج الموقع الخارجي (frontend/backend)، ومبرمج ERPNext اللي هيعمل الإعدادات جوه النظام.

---

## ٠) نظرة سريعة قبل أي كود

### شكل الروابط

| النوع | الشكل | مثال |
|---|---|---|
| قراءة/إنشاء/تعديل مستند | `/api/resource/<DocType>` | `/api/resource/Sales%20Order` |
| مستند واحد بالاسم | `/api/resource/<DocType>/<name>` | `/api/resource/Item/SKU-001` |
| استدعاء دالة مسموحة | `/api/method/<dotted.path>` | `/api/method/frappe.auth.get_logged_user` |

- اسم الـDocType لو فيه مسافة لازم يتعمل له URL-encode: `Sales Order` → `Sales%20Order`، `Item Price` → `Item%20Price`.
- الـ`GET` بياخد البارامترات في الـquery string، والـ`POST`/`PUT` بياخدوا JSON في الـbody مع `Content-Type: application/json`.

### شكل الرد

- **`/api/resource/...`** بيرجع الرد جوه مفتاح `data`:
  ```json
  {"data": [{"name": "SKU-001", "item_name": "T-Shirt"}]}
  ```
  (ده من `frappe/api/__init__.py`: `frappe.response["data"] = data`.)
- **`/api/method/...`** بيرجع جوه مفتاح `message`:
  ```json
  {"message": "Administrator"}
  ```
- **الـ`DELETE`** بيرجع `202` والـbody: `{"data": "ok"}`.
- **الإنشاء (`POST /api/resource/...`)** بيرجع `200` (مش 201) والـbody هو المستند كامل جوه `data`.
- التواريخ بترجع strings زي `"2026-12-22"`، والأرقام أحيانًا strings؛ متعتمدش على نوعها، حوّلها في الكود.

### الـCompany والـWarehouse

كل أوردر لازم يكون له `company`، وكل بند محتاج `warehouse` (أو `set_warehouse` على مستوى الأوردر). القيم دي بتتغير من نظام لتاني، فخُدها من الـAPI ومتكتبهاش ثابتة في الكود:

```
GET /api/resource/Company?fields=["name","default_currency"]&limit_page_length=1
GET /api/resource/Warehouse?filters=[["is_group","=",0]]&fields=["name","company"]&limit_page_length=5
```

---

## ١) المصادقة (Authentication)

> **الأمثلة دي مبنية على السورس الرسمي للنسخة، ولسه محتاجة تتأكد على جهازك بالسكربت اللي في آخر المستند.**

### ١.١ تعمل مستخدم للـAPI (متستخدمش Administrator)

أفضل حل: مستخدم مخصوص للربط، اسمه مثلاً `api.website`، ونوعه **System User**، والأدوار اللي محتاجها بالظبط:

| الدور | ليه |
|---|---|
| `Sales User` | قراءة Item، إنشاء/قراءة Customer، إنشاء Sales Order وsubmit/cancel |
| `Stock User` | قراءة Bin (المخزون) |
| `Sales Master Manager` | **بس لو** الموقع محتاج يقرأ Item Price مباشرة (شوف ٢.٢) |

سيب `Administrator` بعيد خالص عن الموقع. لو المفتاح اتسرّب، تقدر توقف المستخدم ده لوحده.

### ١.٢ إزاي تطلع الـAPI Key والـSecret من داخل ERPNext

1. افتح **User** → المستخدم بتاع الـAPI.
2. روّح لقسم **API Access** (فيه `API Key` و`API Secret`).
3. اضغط **Generate Keys**.
4. هتطلعلك نافذة اسمها **API Keys** فيها الاتنين، وفيها زرار **Download** وزرار **Copy token to clipboard** (بينسخ `key:secret` جاهز).
5. **الـSecret بيظهر مرة واحدة بس.** الرسالة اللي جوه النافذة بتقول: `Store the API secret securely. It won't be displayed again.` لو ضاع، اعمل Generate Keys تاني (ده بيلغي القديم).

الاسم بالحرف من السورس: الحقول `api_access` (Section Break بعنوان "API Access")، `api_key`، `api_secret` — والدالة اللي بتتولد بيها هي `frappe.core.doctype.user.user.generate_keys`.

### ١.٣ شكل الهيدر

```
Authorization: token <api_key>:<api_secret>
```

- فراغ واحد بعد `token`، وبعدين المفتاح، نقطتين، والسر — من غير مسافات.
- لو الهيدر اتبعت غلط (مفيش نقطتين مثلاً) هيرجع **401**.
- فيه طريقة تانية مدعومة في نفس النسخة: **Basic auth** (`Authorization: Basic base64(key:secret)`)، يعني `curl -u key:secret` شغال برضه. الطريقة الأولى أوضح وأنصح بيها.

### ١.٤ تجربة سريعة

```bash
export ERP_BASE="https://erp.example.com"
export ERP_KEY="xxxxxxxxxxxxxxx"
export ERP_SECRET="yyyyyyyyyyyyyyy"

curl -sS "$ERP_BASE/api/method/frappe.auth.get_logged_user" \
  -H "Authorization: token $ERP_KEY:$ERP_SECRET"
# {"message":"api.website"}
```

`frappe.auth.get_logged_user` مسموحة للاستدعاء (whitelisted) وبترجع اسم المستخدم — أحسن "ping" تتأكد بيه إن المفاتيح شغالة قبل أي حاجة.

### ١.٥ من السيرفر بس — ممنوع في المتصفح

- الـAPI Secret **عمره ما يروح للمتصفح**: لا في JavaScript، لا في `localStorage`، لا في تطبيق موبايل، ولا في الـrepo.
- الموقع بتاعك بيكلم ERPNext من **السيرفر بتاعه** (Node/PHP/Python/...)، والمفاتيح بتتقرأ من Environment variables أو من مدير أسرار.
- لو محتاج المتصفح يكلّم ERPNext، خلّي المتصفح يكلّم **سيرفرك**، وسيرفرك هو اللي يكلّم ERPNext.
- بدّل المفاتيح كل فترة، وامسحها فورًا لو حد خرج من الفريق أو المفتاح ظهر في لوج.
- المفتاح بيشتغل **بصلاحيات المستخدم صاحبه** بس. يعني لو المستخدم مش معاه صلاحية يقرأ حاجة، هيرجع 403 حتى لو المفاتيح صح.
- لو المستخدم مفعّل عليه **Restrict IP**، لازم IP سيرفر الموقع يكون مسموح، وإلا الـauth هيفشل.

### ١.٦ مثال من السيرفر (Node.js)

```js
// server-side only — never ship this to the browser
const BASE = process.env.ERP_BASE;          // https://erp.example.com
const AUTH = "token " + process.env.ERP_KEY + ":" + process.env.ERP_SECRET;

async function erp(path, { method = "GET", body } = {}) {
  const res = await fetch(BASE + path, {
    method,
    headers: { Authorization: AUTH, "Content-Type": "application/json", Accept: "application/json" },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  let json; try { json = text ? JSON.parse(text) : null; } catch { json = { raw: text }; }
  if (!res.ok) {
    const err = new Error(`ERP ${res.status}`);
    err.status = res.status;
    err.payload = json;
    throw err;
  }
  return json;
}

// GET returns {"data": ...}, method calls return {"message": ...}
const items = await erp('/api/resource/Item?fields=["name","item_name"]&limit_page_length=5');
console.log(items.data);
```

**متحطش** `Authorization` في أي كود بيوصل للمتصفح، ولا في Postman collection مشترك، ولا في screenshot.

---

## ٢) المنتجات: Item و Item Price والمخزون (Bin)

### ٢.١ قراءة الأصناف — `Item`

```
GET /api/resource/Item
```

| بارامتر | معناه |
|---|---|
| `fields` | JSON array بأسماء الحقول اللي عايزها. لو مش بعته بيرجع `name` بس. |
| `filters` | JSON array من `[field, operator, value]` — العمليات: `=`, `!=`, `>`, `<`, `>=`, `<=`, `in`, `not in`, `like`, `is` (فاضي). |
| `or_filters` | نفس الشكل لكن بـOR. |
| `order_by` | مثال: `modified desc`. |
| `limit_start` / `limit_page_length` | pagination. الافتراضي `limit_page_length` = 20. |
| `limit` | بديل لـ`limit_page_length`. |

الحقول المهمة في Item (من `item.json`): `item_code` (اسم المستند نفسه)، `item_name`، `description`، `item_group`، `stock_uom`، `is_stock_item`، `disabled`، `standard_rate`، `brand`، `has_variants`.

```bash
curl -sS -G "$ERP_BASE/api/resource/Item" \
  -H "Authorization: token $ERP_KEY:$ERP_SECRET" \
  --data-urlencode 'fields=["name","item_name","stock_uom","is_stock_item","disabled","standard_rate"]' \
  --data-urlencode 'filters=[["disabled","=",0],["is_stock_item","=",1]]' \
  --data-urlencode 'limit_page_length=5' \
  --data-urlencode 'order_by=modified desc'
```

الرد (شكل عام — الـpayload الحقيقي بيتأكد بالسكربت):

```json
{
  "data": [
    {
      "name": "SKU-001",
      "item_name": "T-Shirt",
      "stock_uom": "Nos",
      "is_stock_item": 1,
      "disabled": 0,
      "standard_rate": 150.0
    }
  ]
}
```

- **اسم الصنف هو الـ`name`** (الـ`autoname` في Item هو `field:item_code`). يعني `item_code == name`، وده اللي بتحطه في بنود الأوردر.
- `standard_rate` هو سعر مرجعي على الصنف، **مش** السعر اللي بيتباع بيه. السعر الحقيقي من **Item Price**.

### ٢.٢ قراءة السعر — `Item Price`

```
GET /api/resource/Item Price
```

الحقول: `item_code`، `price_list`، `price_list_rate`، `currency`، `uom`، `valid_from`، `valid_upto`، `customer`، `selling`، `buying`.

```bash
curl -sS -G "$ERP_BASE/api/resource/Item%20Price" \
  -H "Authorization: token $ERP_KEY:$ERP_SECRET" \
  --data-urlencode 'fields=["name","item_code","price_list","price_list_rate","currency","uom","valid_from","valid_upto"]' \
  --data-urlencode 'filters=[["item_code","=","SKU-001"],["price_list","=","Standard Selling"],["selling","=",1]]' \
  --data-urlencode 'limit_page_length=5'
```

> ⚠️ **مصيدة صلاحيات مهمة:** في `item_price.json` صلاحية القراءة (read) متدية لـ**`Sales Master Manager`** و**`Purchase Master Manager`** بس. يعني مستخدم الـAPI اللي معاه `Sales User` بس هياخد **403** على `/api/resource/Item Price`. الحل: يا إما تدّي المستخدم دور `Sales Master Manager`، يا إما من **Role Permission Manager** تدّي دوره `read` على DocType `Item Price`، يا إما تسيب السعر لـERPNext نفسه يحسبه وقت إنشاء الأوردر (شوف ٤.٣).

> ⚠️ ملاحظة على الأسعار المتعددة: ممكن يكون لنفس الصنف أكتر من سطر (سعر عام + سعر لعميل معيّن + فترات صلاحية). لو هتقرأ بنفسك، رتّب النتيجة وخُد السطر الأنسب (العميل المحدد قبل العام، والأحدث `valid_from`). **مضمون إنك متكررش السعر غلط أحسن من إنك تختار غلط** — سيب ERPNext يختار (٤.٣) واقرأ `rate` من الرد.

### ٢.٣ قراءة المخزون — `Bin`

`Bin` هو جدول المخزون لكل (صنف × مخزن): صف واحد لكل تركيبة.

```
GET /api/resource/Bin?filters=[["item_code","=","SKU-001"]]
```

الحقول (كلها read-only): `warehouse`، `item_code`، `actual_qty`، `projected_qty`، `reserved_qty`، `ordered_qty`، `indented_qty`، `planned_qty`، `reserved_qty_for_production`، `reserved_qty_for_sub_contract`، `stock_uom`، `valuation_rate`، `stock_value`.

```bash
curl -sS -G "$ERP_BASE/api/resource/Bin" \
  -H "Authorization: token $ERP_KEY:$ERP_SECRET" \
  --data-urlencode 'fields=["warehouse","item_code","actual_qty","projected_qty","reserved_qty","stock_uom"]' \
  --data-urlencode 'filters=[["item_code","=","SKU-001"]]'
```

صلاحية القراءة على `Bin` متاحة لـ`Sales User` و`Stock User` و`Sales Manager` — فمفيش مشكلة هنا.

### ٢.٤ بديل: دالة جاهزة للمخزون

```
GET /api/method/erpnext.stock.utils.get_stock_balance?item_code=SKU-001&warehouse=Stores%20-%20CO
```

- مسموحة للاستدعاء (whitelisted) في النسخة دي.
- بترجع رقم واحد (الـActual Qty) في `message`، وبتشيك على صلاحية قراءة الـItem.
- لو بعت `with_valuation_rate=true` بترجع (كمية، سعر تقييم).
- `erpnext.stock.utils.get_latest_stock_qty` كمان متاحة وبتاخد `item_code` و(اختياري) `warehouse`.

### ٢.٥ حاجة تخص الوحدات (UOM)

- السعر في Item Price ممكن يكون بوحدة مختلفة عن `stock_uom`. التحويل بيتحسب بـ`conversion_factor` في بند الأوردر.
- لو الموقع بيبيع بوحدة مختلفة، لازم يبعت `uom` و`conversion_factor` مع البند، وإلا ERPNext هيفترض `stock_uom` بمعامل 1.

---

## ٣) العملاء: إنشاء وقراءة Customer

### ٣.١ مهم تعرفه الأول

- **اسم مستند الـCustomer مش اسم العميل.** الـ`autoname` بتاعه `naming_series:` يعني الاسم بيطلع زي `CUST-00001`. اسم العميل الحقيقي في حقل `customer_name`.
- يعني لو عايز تلاقي عميل باسم "أحمد علي"، ابحث في `customer_name` مش في `name`.
- اللي بتحطه في الأوردر هو **`name`** (`CUST-00001`)، مش الاسم.

### ٣.٢ قراءة عميل

```bash
# by ERPNext id
curl -sS "$ERP_BASE/api/resource/Customer/CUST-00001" \
  -H "Authorization: token $ERP_KEY:$ERP_SECRET"

# by display name
curl -sS -G "$ERP_BASE/api/resource/Customer" \
  -H "Authorization: token $ERP_KEY:$ERP_SECRET" \
  --data-urlencode 'fields=["name","customer_name","customer_type","territory","default_currency","disabled"]' \
  --data-urlencode 'filters=[["customer_name","=","Ahmed Ali"]]' \
  --data-urlencode 'limit_page_length=1'
```

### ٣.٣ إنشاء عميل

```
POST /api/resource/Customer
```

| حقل | إلزامي | ملاحظات |
|---|---|---|
| `customer_name` | ✅ | الاسم اللي بيتعرض |
| `customer_type` | ✅ (عنده default = `Company`) | `Company` / `Individual` / `Partnership` |
| `customer_group` | مستحسن | لو مش بعته ERPNext بياخد الافتراضي من الإعدادات |
| `territory` | مستحسن | نفس الكلام |
| `default_currency` | اختياري | مهم لو بتعمل أوردر بعملة غير عملة الشركة |
| `tax_id` | اختياري | الرقم الضريبي |
| `email_id` / `mobile_no` | اختياري | بيتملوا من الـContact |

```bash
curl -sS -X POST "$ERP_BASE/api/resource/Customer" \
  -H "Authorization: token $ERP_KEY:$ERP_SECRET" \
  -H "Content-Type: application/json" \
  -d '{
    "customer_name": "Ahmed Ali",
    "customer_type": "Individual",
    "customer_group": "Individual",
    "territory": "Egypt",
    "email_id": "ahmed@example.com"
  }'
```

الرد: `{"data": {"name": "CUST-00042", "customer_name": "Ahmed Ali", ...}}` — خُد `data.name` وديبه في الأوردر.

### ٣.٤ قبل الإنشاء: ابحث الأول

ERPNext مش بيمنع تكرار نفس `customer_name` تلقائيًا. فقبل أي `POST`:

1. `GET /api/resource/Customer?filters=[["customer_name","=","<الاسم>"]]&limit_page_length=1`
2. لو فيه نتيجة → استخدم `name` بتاعها.
3. لو مفيش → أنشئ.

خزّن عندك في الموقع الربط: `site_customer_id → erpnext_customer_name`. ده بيوفر عليك بحث كل أوردر.

### ٣.٥ ربط العميل بالأوردر

في Sales Order حقل `customer` من نوع Link لـCustomer. القيمة = **اسم المستند** (`CUST-00042`). لو بعت اسم مش موجود، الـinsert هيفشل بخطأ Link (`LinkValidationError` → 417).

---

## ٤) الأوردرات: إنشاء Sales Order وsubmit

### ٤.١ الأساسيات

- المستند: **Sales Order** (اسمه في الـURL: `Sales%20Order`).
- `is_submittable = 1`، يعني ليه `docstatus`: **0 = مسودة**، **1 = معتمد (submitted)**، **2 = ملغي (cancelled)**.
- الترقيم التلقائي: `naming_series` افتراضيًا `SAL-ORD-.YYYY.-` → الاسم بيطلع زي `SAL-ORD-2026-00042`. متحاولش تحدد `name` بنفسك.

### ٤.٢ الحقول المطلوبة (من `sales_order.json`)

على مستوى الأوردر:

| حقل | إلزامي | ملاحظات |
|---|---|---|
| `customer` | ✅ | اسم مستند Customer |
| `company` | ✅ | اسم الشركة |
| `transaction_date` | ✅ (default = النهارده) | تاريخ الأوردر |
| `currency` | ✅ (بيتملّى تلقائي) | عملة الأوردر |
| `conversion_rate` | ✅ (بيتملّى تلقائي) | معامل التحويل لعملة الشركة |
| `selling_price_list` | ✅ (بيتملّى تلقائي) | قائمة الأسعار |
| `items` | ✅ | بند واحد على الأقل |
| `order_type` | default = `Sales` | سيبها زي ما هي |
| `delivery_date` | مستحسن جدًا | بياخد أكبر تاريخ من البنود (شوف ٤.٤) |
| `set_warehouse` | اختياري | بيحط نفس المخزن لكل البنود |

على مستوى البند (`Sales Order Item`):

| حقل | إلزامي | ملاحظات |
|---|---|---|
| `item_code` | ✅ | كود الصنف |
| `qty` | ✅ | الكمية |
| `uom` | ✅ (بيتملّى تلقائي من الصنف) | وحدة القياس |
| `conversion_factor` | ✅ (بيتملّى تلقائي = 1) | معامل التحويل |
| `item_name` | ✅ (بيتملّى تلقائي) | اسم الصنف |
| `rate` | مستحسن | سعر الوحدة. لو مش بعته ERPNext يجيبه من قائمة الأسعار |
| `warehouse` | مستحسن | لو مش موجود بياخد الافتراضي من إعدادات الصنف/المخزون |
| `delivery_date` | مستحسن | مطلوب عمليًا لو هتستخدم حجز المخزون |

### ٤.٣ اللي ERPNext بيحسبه لوحده

وقت الحفظ، `AccountsController.validate()` بينادي `set_missing_values()` → `set_price_list_and_item_details()`، واللي بيكمّل للبنود: `item_name`, `description`, `stock_uom`, `uom`, `conversion_factor`, `price_list_rate`, و`rate` من قائمة الأسعار. وكمان بيكمّل للعميل: `customer_name`, `territory`, `customer_group`، وبيظبط `currency`/`conversion_rate`/`selling_price_list`.

**يعني عمليًا** تقدر تبعت الحد الأدنى ده وينفع:

```json
{
  "doctype": "Sales Order",
  "customer": "CUST-00042",
  "company": "My Company",
  "transaction_date": "2026-12-22",
  "delivery_date": "2026-12-29",
  "items": [
    {"item_code": "SKU-001", "qty": 2, "warehouse": "Stores - MC"}
  ]
}
```

لكن **الأفضل والأأمن** إنك تبعت `rate` و`uom` و`warehouse` و`delivery_date` بنفسك، عشان اللي بيتحسب تلقائي بيتغير حسب إعدادات قائمة الأسعار والضرايب.

> ⚠️ الضرايب: `taxes_and_charges` **مش** بتتحسب لوحدها في كل الحالات. لو الموقع بيعرض سعر نهائي للعميل وفيه ضريبة، لازم تتأكد إيه اللي بيحصل عندك (إما تبعت `taxes_and_charges` باسم قالب الضرايب، أو تسيب ERPNext ياخده من إعدادات العميل/الشركة). راجع `grand_total` في الرد، متفترضش.

### ٤.٤ `delivery_date`

من `sales_order.py` (`validate_delivery_date`):

- لو البنود ليها `delivery_date`، الـ`delivery_date` بتاع الأوردر بيبقى **أكبر تاريخ فيهم**.
- لو الأوردر ليه `delivery_date` والبنود مش ليهم، ERPNext بيحط نفس التاريخ في كل بند.
- لو `transaction_date` بعد `delivery_date` → **خطأ ValidationError (417)**.

### ٤.٥ إنشاء الأوردر (مسودة)

```bash
curl -sS -X POST "$ERP_BASE/api/resource/Sales%20Order" \
  -H "Authorization: token $ERP_KEY:$ERP_SECRET" \
  -H "Content-Type: application/json" \
  -d '{
    "doctype": "Sales Order",
    "customer": "CUST-00042",
    "company": "My Company",
    "transaction_date": "2026-12-22",
    "delivery_date": "2026-12-29",
    "po_no": "WEB-2026-000123",
    "items": [
      {
        "item_code": "SKU-001",
        "qty": 2,
        "rate": 150,
        "uom": "Nos",
        "warehouse": "Stores - MC",
        "delivery_date": "2026-12-29"
      }
    ]
  }'
```

الرد بترجع فيه المستند كامل: `name`، `docstatus: 0`، `grand_total`، وكل بند بقى ليه `name` (زي `abc123` — ده الـ`Sales Order Item` name، ساعات تحتاجه).

### ٤.٦ الـSubmit

بعد ما المسودة تتعمل، عندك طريقتين (الاتنين مدعومين في النسخة دي):

**أ) تعديل الـ`docstatus` بـPUT** — ده بيعمل submit فعليًا لأن `check_docstatus_transition` بيحوّل التحويل من 0 لـ1 لـ`submit`:

```bash
curl -sS -X PUT "$ERP_BASE/api/resource/Sales%20Order/SAL-ORD-2026-00042" \
  -H "Authorization: token $ERP_KEY:$ERP_SECRET" \
  -H "Content-Type: application/json" \
  -d '{"docstatus": 1}'
```

**ب) دالة `frappe.client.submit`** (أوضح في النية):

```bash
curl -sS -X POST "$ERP_BASE/api/method/frappe.client.submit" \
  -H "Authorization: token $ERP_KEY:$ERP_SECRET" \
  -H "Content-Type: application/json" \
  -d '{"doc": "{\"doctype\":\"Sales Order\",\"name\":\"SAL-ORD-2026-00042\"}"}'
```

- `frappe.client.submit` بياخد `doc` كـJSON **string** (متسلسل) فيه على الأقل `doctype` و`name`.
- الـsubmit بيشغّل `on_submit` hooks: حجز المخزون، الـwebhooks، تحديث حالة المشروع، إلخ.
- **بعد الـsubmit المستند بيتقفل**: التعديل بيرجع خطأ `UpdateAfterSubmitError` (417) إلا لو الحقل مسموح يتعدل بعد الـsubmit.

### ٤.٧ الإلغاء

```bash
curl -sS -X PUT "$ERP_BASE/api/resource/Sales%20Order/SAL-ORD-2026-00042" \
  -H "Authorization: token $ERP_KEY:$ERP_SECRET" \
  -H "Content-Type: application/json" \
  -d '{"docstatus": 2}'
```

أو `POST /api/method/frappe.client.cancel` بـ`{"doctype":"Sales Order","name":"SAL-ORD-2026-00042"}`.
الإلغاء بيرجّع الحجز (`reserved_qty`) وبيشغّل webhook الـ`on_cancel`.

### ٤.٨ ملاحظة عن `doctype` في الـbody

مش مطلوب في `/api/resource/Sales Order` (الـDocType موجود في الـURL)، لكن وجوده مش بيضر. لو استخدمت `/api/method/frappe.client.insert` يبقى إلزامي:

```bash
curl -sS -X POST "$ERP_BASE/api/method/frappe.client.insert" \
  -H "Authorization: token $ERP_KEY:$ERP_SECRET" \
  -H "Content-Type: application/json" \
  -d '{"doc": "{\"doctype\":\"Sales Order\",\"customer\":\"CUST-00042\",\"company\":\"My Company\",\"items\":[{\"item_code\":\"SKU-001\",\"qty\":1}]}"}'
```

---

## ٥) المخزون: Actual Qty و Projected Qty وإمتى يتحجز

### ٥.١ الفرق بينهم

| الحقل | معناه |
|---|---|
| `actual_qty` | الكمية **الموجودة فعليًا** في المخزن. بتتغير بس لما حركة مخزنية حقيقية تترحّل (Delivery Note / Stock Entry / Purchase Receipt). |
| `projected_qty` | **المتوقع**: الفعلي + الجاي − المحجوز. ده الرقم اللي بيقولك "لو كل الأوردرات اتنفذت، هيتبقى كام". |

المعادلة بالحرف من `erpnext/stock/doctype/bin/bin.py` (`set_projected_qty`):

```
projected_qty = actual_qty
              + ordered_qty
              + indented_qty
              + planned_qty
              - reserved_qty
              - reserved_qty_for_production
              - reserved_qty_for_sub_contract
```

يعني:
- `ordered_qty`: بضاعة متوقع تجي من أوامر شراء.
- `indented_qty`: طلبات صرف (Material Request).
- `planned_qty`: إنتاج مخطط.
- `reserved_qty`: محجوز لأوردرات بيع مفتوحة.
- `reserved_qty_for_production`: محجوز لأوامر إنتاج.
- `reserved_qty_for_sub_contract`: محجوز لمقاول من الباطن.

### ٥.٢ إمتى الكمية بتتحجز؟

1. **وقت إنشاء الأوردر (مسودة):** مفيش حجز خالص. `projected_qty` ما بتتغيرش.
2. **وقت الـsubmit:** `SalesOrder.on_submit()` بينادي `update_reserved_qty()`، واللي بيحدّث `Bin.reserved_qty` لكل (صنف × مخزن). النتيجة: **`reserved_qty` بيزيد و`projected_qty` بيقل، لكن `actual_qty` ما بيتغيرش**.
3. **وقت التسليم (Delivery Note / Stock Entry):** هنا `actual_qty` بيقل، والحجز بيتفك.

يعني الجواب العملي: **الحجز بيحصل عند الـsubmit، والخصم الفعلي عند التسليم.**

### ٥.٣ Stock Reservation Entry (حجز فعلي للكمية)

فيه فوق ده ميزة تانية: **Stock Reservation Entry** — بتحجز كمية **فعلية** لعميل معيّن (بتظهر في `Bin.reserved_stock`).

شرطها (من السورس):

- لازم `Stock Settings → Enable Stock Reservation` يكون **مفعّل**. القيمة الافتراضية **مقفولة (0)**.
- والبند في الأوردر يكون عليه `reserve_stock` (الحقل ده افتراضيًا = 1 في `Sales Order Item`).
- لو الميزة مقفولة، ERPNext بيصفّر `reserve_stock` تلقائيًا وقت الحفظ (`validate_reserved_stock`)، فمفيش SRE.
- لو الميزة مفتوحة، `on_submit` بينادي `create_stock_reservation_entries()`.

**للمبرمج:** متعتمدش على وجود حجز فعلي. اقرأ `projected_qty` (المتوقع) و`actual_qty` (الموجود)، ولو محتاج تعرف المحجوز فعليًا اقرأ `reserved_qty` و`reserved_stock` من Bin، **واتأكد من مبرمج ERPNext** إن كان `Enable Stock Reservation` مفعّل عندكم ولا لأ.

### ٥.٤ إزاي تقرر لو الأوردر ينفع؟

```
available ≈ projected_qty   (بعد ما تحسب الـreserved_qty اللي أصلاً جوّاه)
```

- `projected_qty >= qty` → عادي، الأوردر هيتحجز من المتوقع.
- `projected_qty < qty` → الكمية مش كفاية. ERPNext **مش** هيمنعك من إنشاء Sales Order (بيطلع تحذير overflow بس). المنع الحقيقي بيحصل عند التسليم.
- لو عايز تمنع البيع الزيادة، اعمل الفحص في موقعك قبل ما تعمل الأوردر، أو استخدم إعداد **"Allow Negative Stock"** في Stock Settings لو هو مقفول هيمنع الحركة وقت التسليم.

### ٥.٥ التوقيت والتحديث

`Bin` بيتحدّث في نفس الـtransaction اللي بترحّل الحركة. يعني بعد `POST` أوردر + `submit`، اقرأ `Bin` تاني هتلاقي `projected_qty` اتغير. مفيش تأخير مزامنة.

---

## ٦) الـWebhooks: إزاي ERPNext يبلّغ موقعك

### ٦.١ الإعداد جوه ERPNext

روّح **Integrations → Webhook → New** (DocType اسمه `Webhook`):

| الحقل | القيمة المقترحة |
|---|---|
| `webhook_doctype` | `Sales Order` |
| `webhook_docevent` | `on_submit` (أو `on_update` / `on_cancel` — شوف الجدول تحت) |
| `enabled` | ✅ |
| `request_url` | `https://yoursite.com/webhooks/erpnext/order` |
| `request_method` | `POST` |
| `request_structure` | `JSON` |
| `webhook_data` | صفوف: `key` (اسم الحقل عندك) ← `fieldname` (اسم الحقل في ERPNext) |
| أو `webhook_json` | قالب Jinja بيرجع JSON كامل |
| `condition` | شرط اختياري بيتقيّم على المستند، مثال: `doc.docstatus == 1` |
| `enable_security` + `webhook_secret` | ✅ **لازم** |
| `timeout` | 5 ثواني افتراضي |
| `webhook_headers` | أي هيدرز إضافية (مثال: `Content-Type: application/json`) |

**الأحداث المتاحة (`webhook_docevent`):** `after_insert`, `on_update`, `on_submit`, `on_cancel`, `on_trash`, `on_update_after_submit`, `on_change`.
`on_submit` / `on_cancel` / `on_update_after_submit` بتشتغل بس على DocTypes قابلة للـsubmit (زي Sales Order) — غير كده النظام بيرفض الإعداد.

**اللي بيتبعت:** الـpayload **مش** المستند كامل. هو بس الحقول اللي اخترتها في `webhook_data` (أو اللي في قالب `webhook_json`). لازم تحدد كل حقل محتاجه.

مثال `webhook_data`:

| key | fieldname |
|---|---|
| `event` | `status` |
| `order_name` | `name` |
| `customer` | `customer` |
| `customer_name` | `customer_name` |
| `grand_total` | `grand_total` |
| `currency` | `currency` |
| `transaction_date` | `transaction_date` |
| `delivery_date` | `delivery_date` |
| `docstatus` | `docstatus` |
| `po_no` | `po_no` |
| `modified` | `modified` |

### ٦.٢ سلوك الإرسال (مهم جدًا للتصميم)

من `frappe/integrations/doctype/webhook/__init__.py` و`webhook.py`:

- الـwebhook **بيتأجل لحد ما الـtransaction تتعمل commit** (`after_commit`)، بعدين بيتحط في queue.
- في نفس الـtransaction، لو نفس المستند اتعدل أكتر من مرة، **بيتبعت مرة واحدة بالحالة الأخيرة** (بيتصفّى على `(webhook, doc name)`).
- الإرسال بيحصل في **background worker**، يعني **بعد** ما الـAPI رد على الموقع. الرد بتاع ERPNext على `POST /api/resource/Sales Order` **مش** معناه إن الـwebhook وصل.
- لو الطرف التاني رجّع خطأ أو ماردّش: **3 محاولات** بفاصل زمني، والـtimeout الافتراضي **5 ثواني**.
- كل محاولة بتتسجل في **Webhook Request Log** (فيه الـresponse والـerror) — ده أول مكان تبص فيه لو الـwebhook مش واصل.
- **النتيجة:** التسليم **at-least-once**، وممكن يوصل **مكرر**، وممكن يوصل **بعد** تحديث أحدث للمستند، وممكن يوصل **مش بالترتيب**.

يعني: موقعك لازم يتعامل مع الـwebhook كـ**إشعار إن فيه حاجة اتغيرت**، مش كـ"الحقيقة النهائية". الأضمن: خُد `name` من الـpayload واقرأ المستند من الـAPI لو محتاج بيانات مضمونة.

### ٦.٣ الأمان: التوقيع (Signature)

لو `enable_security` مفعّل، ERPNext بيبعت هيدر اسمه:

```
X-Frappe-Webhook-Signature
```

قيمته = **base64( HMAC-SHA256( secret , raw_body ) )** — بالحرف من `get_webhook_headers`:

```python
signature = base64.b64encode(
    hmac.new(webhook.get_password("webhook_secret").encode("utf8"),
             frappe.as_json(data).encode("utf8"),
             hashlib.sha256).digest()
)
```

- الـ`raw_body` هو **نفس البايتات** اللي اتبعتت في الـbody. لازم تتحقق على الـ**raw body قبل أي JSON parsing**.
- المقارنة تكون **timing-safe**.

**Node.js (Express):**

```js
const crypto = require("crypto");

app.post("/webhooks/erpnext/order",
  express.raw({ type: "*/*" }),          // raw body, not express.json()
  (req, res) => {
    const secret = process.env.ERP_WEBHOOK_SECRET;
    const received = req.get("X-Frappe-Webhook-Signature") || "";
    const expected = crypto.createHmac("sha256", secret).update(req.body).digest("base64");

    const a = Buffer.from(received);
    const b = Buffer.from(expected);
    if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) {
      return res.status(401).send("bad signature");
    }

    const payload = JSON.parse(req.body.toString("utf8"));
    res.status(200).send("ok");           // رد بسرعة، والشغل بعد كده في queue
    enqueueOrderSync(payload);            // idempotent (شوف القسم ٧)
  });
```

**Python (Flask):**

```python
import base64, hmac, hashlib
from flask import request, abort

@app.post("/webhooks/erpnext/order")
def erp_webhook():
    raw = request.get_data()                      # raw bytes
    received = request.headers.get("X-Frappe-Webhook-Signature", "")
    expected = base64.b64encode(
        hmac.new(os.environ["ERP_WEBHOOK_SECRET"].encode(), raw, hashlib.sha256).digest()
    ).decode()
    if not hmac.compare_digest(received, expected):
        abort(401)
    payload = request.get_json(force=True)
    ...
    return "ok", 200
```

### ٦.٤ ملاحظات أمان إضافية

- **متثقش في الـpayload كحقيقة مالية.** لو الـwebhook بيقول الأوردر اتلغى، اقفل الأوردر عندك، لكن لو محتاج المبلغ النهائي اقرأه من الـAPI.
- **رد بسرعة 200.** الـtimeout 5 ثواني، والـretry بعد كده. خلّي المعالجة في queue عندك.
- **`Content-Type`:** الـbody بيتبعت كـJSON string، والـheaders فيها التوقيع + أي هيدر انت ضفته في `webhook_headers` بس. لو محتاج `Content-Type: application/json` ضيفه بنفسك من `webhook_headers`، و**متعتمدش** عليه في الكود — اقرأ الـbody الخام وحلّله.
- **IP allow-list** على الـwebhook endpoint بتاعك لو الـERP على IP معروف.
- **متسجلش الـsecret** في اللوجز، ومتحطهوش في الكود.

---

## ٧) منع تكرار الأوردر (Idempotency)

### ٧.١ المشكلة

الـwebhook ممكن يوصل مرتين. و`POST /api/resource/Sales Order` لو اتعاد (شبكة قطعت والموقع جرّب تاني) بيعمل **أوردر تاني** — مفيش حاجة في ERPNext v15 بتمنع ده لوحدها.

**الحقيقة من السورس:** الـ`create_doc` في `frappe/api/v1.py` بيعمل `frappe.new_doc(doctype, **data).insert()` على طول، وSales Order **مفيهوش** حقل "external reference" ولا idempotency key، و`name` بيتولد من `naming_series` (مش انت اللي تحدده). يعني **الحماية لازم تيجي منك**.

### ٧.٢ الحل الموصى به: حقل خارجي بـUnique

1. في ERPNext: **Customize Form → Sales Order → Add Custom Field**
   - Label: `External Order Ref`
   - Fieldname: `custom_external_order_ref`
   - Type: `Data`
   - ✅ **Unique** (مهم جدًا)
   - (اختياري) Read Only + Hidden
2. الـ`Unique` بيعمل **unique index في الداتابيز** (ده سلوك frappe: `unique` على العمود → `unique` constraint)، فأي محاولة إدخال مكررة بترمي `DuplicateEntryError` → **HTTP 409**.
3. الموقع بيبعت نفس القيمة في كل محاولة: `"custom_external_order_ref": "WEB-2026-000123"`.

**الـflow الصح:**

```
1. GET /api/resource/Sales Order?filters=[["custom_external_order_ref","=","WEB-2026-000123"]]&fields=["name","docstatus","grand_total"]
   → لقيت؟ رجّع نفس الأوردر للمستخدم. خلاص.
2. مفيش؟ POST /api/resource/Sales Order بالـref.
3. رجع 409؟ يعني حد تاني سبقك (أو retry) →
   GET تاني بالـref وخُد اللي موجود.
```

كده الـretry آمن ١٠٠٪، حتى لو الطلبين وصلوا في نفس اللحظة (الـunique index هو الحكم).

### ٧.٣ بديل بدون Custom Field

استخدم `po_no` (حقل موجود أصلاً في Sales Order اسمه "Customer's Purchase Order") وخزّن فيه الـref بتاعك، وابحث عليه قبل الإنشاء.

- ✅ مفيش أي تعديل على النظام.
- ⚠️ **مش unique** — لو طلبين دخلوا في نفس اللحظة، الاتنين هيتعملوا. لازم يكون عندك قفل (lock) على مستوى موقعك (مثلاً unique index في داتابيز موقعك على الـref، أو queue).
- ⚠️ `po_no` بيطبع في الأوردر اللي بيتبعت للعميل، فمتكتبش فيه حاجة داخلية غريبة.

### ٧.٤ الـwebhook كمان محتاج idempotency

لو موقعك بيعمل حاجة عند وصول الـwebhook (يخصم، يبعت إيميل، يعلّم الأوردر مدفوع):

- اعمل **unique key** عندك على `(erp_order_name, docstatus)` أو على `(erp_order_name, event, modified)`.
- لو الـkey موجود → تجاهل الحدث (return 200 عادي، مش خطأ).
- خزّن `name` + `docstatus` + `modified` من الـpayload، وبص على `modified` لتحديد الأحدث.
- الـwebhook مش بيبعت ID للحدث نفسه، فـ`(doc name + docstatus + modified)` هو أقرب حاجة لمعرّف فريد.

### ٧.٥ قاعدة عامة

- **كل عملية إنشاء** في ERPNext لازم يكون ليها مفتاح من عندك.
- **الـ409 مش خطأ** في حالة الـretry: معناه "الأوردر موجود بالفعل" — اتعامل معاه كنجاح.

---

## ٨) الأخطاء: الشكل والأكواد والتعامل

### ٨.١ أكواد الـHTTP في frappe 15

من `frappe/exceptions.py` و`frappe/app.py` (`http_status_code = getattr(e, "http_status_code", 500)`):

| الكود | معناها | إمتى تحصل |
|---|---|---|
| `200` | نجاح | قراءة، إنشاء، تعديل، submit |
| `202` | اتقبل | `DELETE` |
| `400` | طلب غلط | هيدر Authorization مش متشكل صح (`CSRFTokenError` ووراثته) |
| `401` | المصادقة فشلت | مفتاح غلط، سر غلط، مستخدم مقفول، IP ممنوع |
| `403` | ممنوع | المستخدم مش معاه صلاحية على الـDocType/المستند |
| `404` | مش موجود | اسم مستند غلط، DocType غلط، method مش موجودة |
| `409` | تعارض | اسم مكرر / unique constraint (`DuplicateEntryError`) |
| `413` | كبير أوي | حجم الطلب |
| `415` | نوع غير مدعوم | `UnsupportedMediaType` |
| `417` | **فشل تحقق (ValidationError)** | **أي خطأ منطقي في ERPNext**: حقل إلزامي ناقص، صنف مش موجود، تاريخ غلط، تعديل بعد submit... |
| `429` | محاولات كتير | Rate limit |
| `500` | خطأ سيرفر | exception مش متوقع (باگ أو إعداد ناقص) |
| `503` | الخدمة مش متاحة | النظام بيتحدث / queue متخن |
| `508` | deadlock/timeout في الداتابيز | إعادة محاولة عادةً تنجح |

> ⚠️ **أهم نقطة عملية:** `417` هو كود **كل** أخطاء الـvalidation. يعني لو الرد 417 متقولش "المشكلة في الشبكة" — ده ERPNext بيرفض البيانات، والرسالة نفسها جوه الـbody. و`409` مش دايماً "مشكلة" — في حالة الـretry معناه "الأوردر موجود".

### ٨.٢ شكل الـbody

من `frappe/utils/response.py` (`report_error` و`_make_logs_v1`)، الخطأ بيرجع JSON فيه (حسب الحالة):

```json
{
  "exc_type": "ValidationError",
  "exception": "frappe.exceptions.ValidationError: Could not find Item: SKU-999",
  "_server_messages": "[\"{\\\"message\\\": \\\"Could not find Item: SKU-999\\\", \\\"indicator\\\": \\\"red\\\", \\\"raise_exception\\\": 1}\"]"
}
```

- `_server_messages` **string** جواه **JSON array** جواه **JSON strings** — يعني محتاج **تحليل مرتين (double parse)**.
- `exc_type` و`exception` بيظهروا **بس** لو خيار "Allow Error Traceback" في System Settings مفعّل وللمستخدم صلاحية system user. في الإنتاج كتير بيتقفلوا، فـ**متعتمدش عليهم**؛ اعتمد على كود الـHTTP + `_server_messages`.
- ممكن يجي `_error_message` كمان لبعض الأخطاء.

**JavaScript — استخراج الرسالة:**

```js
function erpErrorMessage(payload) {
  if (!payload) return "Unknown error";
  const out = [];
  const raw = payload._server_messages;
  if (raw) {
    try {
      for (const s of JSON.parse(raw)) {
        try { out.push(JSON.parse(s).message); } catch { out.push(s); }
      }
    } catch { out.push(raw); }
  }
  if (payload._error_message) out.push(payload._error_message);
  if (payload.exception) out.push(payload.exception);
  return out.filter(Boolean).join(" | ") || "Unknown error";
}
```

**Python:**

```python
import json

def erp_error_message(payload: dict) -> str:
    msgs = []
    raw = payload.get("_server_messages")
    if raw:
        try:
            for s in json.loads(raw):
                try:
                    msgs.append(json.loads(s).get("message", s))
                except Exception:
                    msgs.append(s)
        except Exception:
            msgs.append(raw)
    if payload.get("_error_message"):
        msgs.append(payload["_error_message"])
    if payload.get("exception"):
        msgs.append(payload["exception"])
    return " | ".join(m for m in msgs if m) or "Unknown error"
```

- الرسالة ممكن تكون فيها **HTML** (`<br>`, `<b>`) — نضّفها قبل ما تعرضها للمستخدم.
- الرسالة بتيجي بلغة المستخدم في ERPNext (ممكن تكون عربي). متبنيش منطق على نص الرسالة، ابني على الكود.

### ٨.٣ إمتى تعيد المحاولة؟

| الحالة | القرار |
|---|---|
| `401` | ❌ متعيدش. المفاتيح غلط أو المستخدم مقفول. |
| `403` | ❌ متعيدش. صلاحيات ناقصة — كلّم مبرمج ERPNext. |
| `404` | ❌ متعيدش (إلا لو السبب إن الأوردر لسه بيتعمل → استنى). |
| `409` | ✅ ده مش خطأ. اقرأ الموجود بالـref وكمّل. |
| `417` | ❌ متعيدش بنفس البيانات. صحّح البيانات. |
| `429` | ✅ استنى (Exponential backoff) وجرّب. |
| `500` | ⚠️ جرّب مرة أو مرتين بفاصل. لو كرر، فيه مشكلة في النظام. |
| `503` | ✅ استنى دقيقة وجرّب. |
| `508` | ✅ جرّب تاني. |
| Timeout / شبكة | ✅ جرّب، **بشرط** إن الأوردر فيه `custom_external_order_ref` وإلا هيتكرر. |

قاعدة الـbackoff: `1s, 2s, 4s, 8s` بحد أقصى 4 محاولات، مع jitter.

### ٨.٤ أخطاء شائعة وحلولها

| الرسالة (تقريبًا) | السبب | الحل |
|---|---|---|
| `Could not find Item: X` | كود الصنف غلط أو متوقف | راجع `item_code` من `/api/resource/Item` |
| `Could not find Customer: X` | بعت اسم العميل بدل `name` | ابعت `CUST-00001` |
| `Value missing for Sales Order Item: Warehouse` | مفيش مخزن | ابعت `warehouse` أو `set_warehouse` |
| `Row #1: Delivery Date is mandatory` / `cannot be before` | تاريخ التسليم | صحّح `delivery_date` |
| `Not permitted` (403) | صلاحية ناقصة | دور المستخدم |
| `Invalid Request` (400) | هيدر Authorization متشكل غلط | `token key:secret` |
| `UpdateAfterSubmitError` | بتعدل مستند معتمد | اعمل أوردر جديد أو عدّل قبل الـsubmit |

---

## ٩) خريطة الحقول: موقعك ↔ ERPNext

| حقل الموقع | حقل ERPNext | ملاحظات |
|---|---|---|
| `order_id` / `external_ref` | `custom_external_order_ref` (حقل مخصص) | لازم Unique — القسم ٧ |
| `order_id` (للعرض) | `po_no` | لو مش عايز حقل مخصص |
| `erp_order_name` | `Sales Order.name` | زي `SAL-ORD-2026-00042` — ده اللي تحفظه عندك |
| `status` | `docstatus` + `status` | 0/1/2 + `Draft`/`To Deliver and Bill`/`Completed`/`Cancelled` |
| `customer_id` | `Customer.name` | `CUST-00042` |
| `customer_name` | `Customer.customer_name` | الاسم المعروض |
| `customer_email` | `Customer.email_id` أو `Contact.email_id` | |
| `customer_phone` | `Customer.mobile_no` | |
| `company` | `Sales Order.company` | لازم |
| `currency` | `Sales Order.currency` | |
| `order_date` | `transaction_date` | `YYYY-MM-DD` |
| `delivery_date` | `delivery_date` (على الأوردر والبند) | لازم يكون ≥ `transaction_date` |
| `items[].sku` | `items[].item_code` | |
| `items[].name` | `items[].item_name` | بيتملّى تلقائي |
| `items[].qty` | `items[].qty` | |
| `items[].unit_price` | `items[].rate` | لو مش بعته بيتجاب من قائمة الأسعار |
| `items[].list_price` | `items[].price_list_rate` | سعر القائمة قبل الخصم |
| `items[].uom` | `items[].uom` + `conversion_factor` | |
| `items[].warehouse` | `items[].warehouse` | أو `set_warehouse` |
| `items[].line_total` | `items[].amount` | بيتحسب تلقائي (`qty × rate`) |
| `subtotal` | `net_total` / `total` | |
| `tax_total` | `total_taxes_and_charges` | |
| `grand_total` | `grand_total` | |
| `discount` | `additional_discount_percentage` / `discount_amount` | |
| `notes` | `terms` أو `items[].description` | |
| `shipping_address` | `shipping_address_name` | لازم يكون Address موجود |
| `price_list` | `selling_price_list` | |
| `created_at` | `creation` | |
| `updated_at` | `modified` | استخدمه في idempotency الـwebhook |
| `stock_on_hand` | `Bin.actual_qty` | |
| `stock_available` | `Bin.projected_qty` | |

---

## ١٠) قائمة اختبار: ١٢ حالة لازم تعديها قبل ما تقول "خلصت"

اعملهم بالترتيب على **site تجريبي**، مش على الإنتاج.

| # | الاختبار | اللي المفروض يحصل |
|---|---|---|
| ١ | `GET /api/method/frappe.auth.get_logged_user` بالمفاتيح الصح | `200` والرد `{"message":"<اسم مستخدم الـAPI>"}` |
| ٢ | نفس الطلب بسر غلط (غيّر حرف واحد) | `401` — والموقع بتاعك بيعرض رسالة واضحة ومش بيكرر المحاولة |
| ٣ | قراءة أصناف: `GET /api/resource/Item` بـ`fields` و`filters` | `200` و`data` فيها أصناف مفعّلة بس (`disabled = 0`) |
| ٤ | قراءة سعر: `GET /api/resource/Item Price` لصنف له سعر في `Standard Selling` | `200` وسعر مطابق للي في ERPNext (أو `403` لو المستخدم مش `Sales Master Manager` — وده متوقع، شوف ٢.٢) |
| ٥ | قراءة مخزون: `GET /api/resource/Bin` لصنف موجود + `get_stock_balance` | الرقمين متطابقين مع شاشة Stock Balance في ERPNext |
| ٦ | إنشاء عميل جديد، وبعدين نفس الطلب تاني | الأول `200` و`name` جديد؛ التاني **ميعملش عميل مكرر** (بفضل البحث اللي في ٣.٤) |
| ٧ | إنشاء أوردر بالحد الأدنى (customer + company + items بند واحد بـitem_code وqty) | `200` و`docstatus: 0` و`grand_total` متحسوب (يعني ERPNext كمّل `rate` و`uom`) |
| ٨ | إنشاء أوردر كامل (rate + uom + warehouse + delivery_date + external ref) | `200`، وكل بند رجع فيه `amount` و`warehouse` صح |
| ٩ | submit الأوردر (`docstatus: 1`) وبعدها اقرأ `Bin` | `docstatus: 1`، و`reserved_qty` زاد و`projected_qty` قل بنفس الكمية، و`actual_qty` **ما اتغيرش** |
| ١٠ | كرر نفس الـ`POST` بنفس الـexternal ref | **مفيش أوردر تاني**: يا إما `409` والموقع بيرجّع الموجود، يا إما الـpre-check لقطه |
| ١١ | ابعت نفس الـwebhook مرتين بنفس الـpayload (بالتوقيع الصح) | الموقع بيعالج مرة واحدة بس، والتانية بترجع `200` من غير أي أثر |
| ١٢ | ابعت أوردر بصنف مش موجود، وبعدها أوردر بـ`delivery_date` قبل `transaction_date` | الأول `417` والرسالة بتظهر للمستخدم مقروءة؛ التاني `417` برسالة تاريخ. **مفيش أوردر اتعمل** في الحالتين |

**زيادة (مهمة):** بعد الاختبار ١١، ابعت webhook **بتوقيع غلط** وتأكد إنه اترفض بـ`401` ومحدش عمل أي حاجة.

**تنضيف بعد الاختبار:** الأوردرات اللي عملتها في التجربة: لو مسودة → `DELETE /api/resource/Sales Order/<name>`، ولو معتمد → `PUT` بـ`{"docstatus": 2}` الأول وبعدين امسحه.

---

## ١١) السكربت: شغّله على الـbench بتاعك وطلّع الردود الحقيقية

ده سكربت واحد بيختبر التلات endpoints اللي في المستند ده (أصناف، مخزون، إنشاء أوردر) وبيطبع **الـHTTP status + الـbody الحقيقي** لكل واحد. شغّله على السيرفر اللي فيه ERPNext (أو أي جهاز بيوصل له) بالبيئة بتاعتك.

الملف موجود كمان لوحده في الريبو باسم **`api-smoke-test.sh`** — تقدر تنزّله وتشغّله على طول من غير ما تنسخ من هنا. النسخة اللي تحت هي نفس الملف بالظبط.

**قبل التشغيل:**

- محتاج `curl` و`python3` (موجودين على أي bench).
- محتاج مستخدم API مفاتيحه شغالة (القسم ١).
- محتاج على الأقل: شركة، وعميل، وصنف مخزوني له صف في `Bin` (أو مخزن موجود).

**التشغيل:**

```bash
export ERP_BASE="https://erp.example.com"   # أو http://localhost:8000 لو bench start
export ERP_KEY="..."
export ERP_SECRET="..."
export ERP_ITEM="SKU-001"                   # اختياري: كود الصنف (أو أكواد بفاصلة)
bash api-smoke-test.sh

# ولو عايز تختبر الـsubmit كمان (هيحجز مخزون فعلي):
SUBMIT=1 bash api-smoke-test.sh
```

- السكربت **بيعمل مسودة** بس (مش بيعتمد الأوردر) إلا لو `SUBMIT=1`.
- بيستخدم `po_no` كـexternal reference، وبيعمل pre-check عليه قبل الإنشاء (القسم ٧).
- في الآخر بيطبع أوامر الإلغاء والمسح عشان تنضّف بعد التجربة.
- لو أي خطوة رجّعت كود مش متوقع، الـbody المطبوع هو اللي يقولك السبب (القسم ٨).

```bash
#!/usr/bin/env bash
# =============================================================================
# api-smoke-test.sh  |  ERPNext 15 API smoke test
# -----------------------------------------------------------------------------
# EN: One script, three real calls against your ERPNext site:
#       1) list items            GET  /api/resource/Item
#       2) read stock            GET  /api/resource/Bin
#                                GET  /api/method/erpnext.stock.utils.get_stock_balance
#       3) create a Sales Order  POST /api/resource/Sales%20Order   (DRAFT only)
#     It prints the real HTTP status and JSON body of every call.
#     Nothing is submitted unless you set SUBMIT=1.
#
# AR: سكربت واحد بيعمل تلات نداءات حقيقية على موقع ERPNext بتاعك: قراءة أصناف،
#     قراءة مخزون، وإنشاء أوردر بيع (مسودة بس). بيطبع كود الـHTTP والرد الحقيقي
#     لكل نداء. مش بيعتمد الأوردر إلا لو ظبطت SUBMIT=1.
#
# Required / مطلوب:
#   ERP_BASE    site URL / رابط الموقع      e.g. https://erp.example.com
#   ERP_KEY     API key  / مفتاح الـAPI     User > API Access > Generate Keys
#   ERP_SECRET  API secret / السر
#
# Optional / اختياري:
#   ERP_ITEM       item code(s) / كود الصنف أو أكواد مفصولة بفاصلة
#                  e.g. "SKU-001" or "SKU-001,SKU-002"
#                  default: first stock item on the site / الافتراضي: أول صنف مخزوني
#   ERP_WAREHOUSE  warehouse / المخزن       default: the item's Bin warehouse
#   ERP_CUSTOMER   customer id / كود العميل e.g. CUST-00001 (default: first customer)
#   ERP_COMPANY    company / الشركة         (default: first company)
#   SUBMIT=1       also submit the order / يعتمد الأوردر كمان (reserves stock)
#
# Run / التشغيل:
#   export ERP_BASE="https://erp.example.com"
#   export ERP_KEY="xxxxxxxxxxxxxxx"
#   export ERP_SECRET="yyyyyyyyyyyyyyy"
#   export ERP_ITEM="SKU-001"          # اختياري / optional
#   bash api-smoke-test.sh
#   SUBMIT=1 bash api-smoke-test.sh    # كمان بيعتمد الأوردر / also submits it
#
# Needs / محتاج: bash, curl, python3.
# =============================================================================

set -uo pipefail

: "${ERP_BASE:?set ERP_BASE, e.g. https://erp.example.com}"
: "${ERP_KEY:?set ERP_KEY (User > API Access > Generate Keys)}"
: "${ERP_SECRET:?set ERP_SECRET}"

ERP_BASE="${ERP_BASE%/}"
AUTH="Authorization: token ${ERP_KEY}:${ERP_SECRET}"
SUBMIT="${SUBMIT:-0}"

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
LAST_CODE=""; LAST_BODY="$TMP/last.json"
ITEM=""; WH=""; CUST=""; COMPANY=""; ORDER=""
FAILED=0

enc() { python3 -c 'import sys,urllib.parse;print(urllib.parse.quote(sys.argv[1],safe=""))' "$1"; }
jget() { python3 -c 'import json,sys
try:
    d=json.load(open(sys.argv[1],encoding="utf-8"))
except Exception:
    print(""); raise SystemExit
cur=d
for k in sys.argv[2].split("."):
    try:
        if isinstance(cur,list):
            cur=cur[int(k)]
        elif isinstance(cur,dict):
            cur=cur.get(k)
        else:
            cur=None
    except Exception:
        cur=None
    if cur is None: print(""); raise SystemExit
print(cur)' "$1" "$2"; }

call() { # call <label> <METHOD> <path> [json-body]
  local label="$1" method="$2" path="$3" body="${4:-}"
  if [ -n "$body" ]; then
    LAST_CODE=$(curl -sS --max-time 40 -X "$method" \
      -H "$AUTH" -H "Accept: application/json" -H "Content-Type: application/json" \
      -d "$body" -o "$LAST_BODY" -w '%{http_code}' "$ERP_BASE$path")
  else
    LAST_CODE=$(curl -sS --max-time 40 -X "$method" \
      -H "$AUTH" -H "Accept: application/json" \
      -o "$LAST_BODY" -w '%{http_code}' "$ERP_BASE$path")
  fi
  [ -f "$LAST_BODY" ] || : > "$LAST_BODY"
  printf '\n---- %s -> HTTP %s\n' "$label" "$LAST_CODE"
  python3 - "$LAST_BODY" <<'PY'
import json,sys
try:
    raw=open(sys.argv[1],encoding="utf-8",errors="replace").read()
except Exception:
    raw=""
if not raw.strip():
    print("(no response body)"); raise SystemExit
try:
    print(json.dumps(json.loads(raw),indent=2,ensure_ascii=False)[:3500])
except Exception:
    print(raw[:3500])
PY
}

echo "=================================================================="
echo " ERPNext API smoke test"
echo " base: $ERP_BASE"
echo "=================================================================="

# ---------------------------------------------------------------- 0) auth
call "0) auth check" GET "/api/method/frappe.auth.get_logged_user"
if [ "$LAST_CODE" != "200" ]; then
  echo "!! Authentication failed (HTTP $LAST_CODE). Fix ERP_KEY/ERP_SECRET or the user's enabled/IP restrictions."
  exit 1
fi
WHOAMI=$(jget "$LAST_BODY" "message")
echo ">> logged in as: $WHOAMI"

# ------------------------------------------------------------- 1) items
FIELDS='["name","item_name","stock_uom","is_stock_item","disabled"]'
FILTERS='[["disabled","=",0],["is_stock_item","=",1]]'
call "1) items (GET /api/resource/Item)" GET \
  "/api/resource/Item?fields=$(enc "$FIELDS")&filters=$(enc "$FILTERS")&limit_page_length=3&order_by=$(enc 'modified desc')"
AUTO_ITEM=$(jget "$LAST_BODY" "data.0.name")
ITEM="${ERP_ITEM:-}"            # ERP_ITEM may be "SKU-1,SKU-2" — the order uses the first
ITEM="${ITEM%%,*}"
[ -z "$ITEM" ] && ITEM="$AUTO_ITEM"
if [ -z "$ITEM" ]; then
  echo "!! No stock item found. Create one, or pass ERP_ITEM=YOUR-SKU."
fi
echo ">> using item: ${ITEM:-<none>}"

# ------------------------------------------------------- 2) stock (Bin)
if [ -n "$ITEM" ]; then
  call "2a) stock by Bin" GET \
    "/api/resource/Bin?filters=$(enc "[[\"item_code\",\"=\",\"$ITEM\"]]")&fields=$(enc '["warehouse","actual_qty","projected_qty","reserved_qty","stock_uom"]')&limit_page_length=5"
  WH=$(jget "$LAST_BODY" "data.0.warehouse")
  if [ -z "$WH" ]; then
    call "2a-bis) fallback warehouse list" GET \
      "/api/resource/Warehouse?filters=$(enc '[["is_group","=",0]]')&fields=$(enc '["name","company"]')&limit_page_length=1"
    WH=$(jget "$LAST_BODY" "data.0.name")
  fi
  WH="${ERP_WAREHOUSE:-$WH}"
  echo ">> using warehouse: ${WH:-<none>}"
  if [ -n "$WH" ]; then
    call "2b) stock balance (method)" GET \
      "/api/method/erpnext.stock.utils.get_stock_balance?item_code=$(enc "$ITEM")&warehouse=$(enc "$WH")"
  fi
fi

# ------------------------------------------------- 3) create draft order
call "3a) pick a customer" GET \
  "/api/resource/Customer?fields=$(enc '["name","customer_name"]')&filters=$(enc '[["disabled","=",0]]')&limit_page_length=1"
CUST=$(jget "$LAST_BODY" "data.0.name")
call "3b) pick a company" GET \
  "/api/resource/Company?fields=$(enc '["name","default_currency"]')&limit_page_length=1"
COMPANY=$(jget "$LAST_BODY" "data.0.name")
CUST="${ERP_CUSTOMER:-$CUST}"
COMPANY="${ERP_COMPANY:-$COMPANY}"

if [ -z "$CUST" ] || [ -z "$COMPANY" ] || [ -z "$ITEM" ] || [ -z "$WH" ]; then
  echo
  echo "!! Missing prerequisites (customer/company/item/warehouse)."
  echo "   customer=${CUST:-none} company=${COMPANY:-none} item=${ITEM:-none} warehouse=${WH:-none}"
  echo "   Fix by passing ERP_CUSTOMER / ERP_COMPANY / ERP_ITEM / ERP_WAREHOUSE,"
  echo "   or create a Customer and make sure the item has a Bin row in some warehouse."
  exit 2
fi

REF="WEB-SMOKE-$(date +%Y%m%d%H%M%S)"
echo
echo ">> external ref for this run: $REF"

# idempotency pre-check on the ref (po_no is used here because it exists on every site;
# if you added a unique custom field, swap the filter fieldname below).
call "3c) look for an existing order with this ref" GET \
  "/api/resource/Sales%20Order?filters=$(enc "[[\"po_no\",\"=\",\"$REF\"]]")&fields=$(enc '["name","docstatus","grand_total"]')&limit_page_length=1"
EXIST=$(jget "$LAST_BODY" "data.0.name")

ORDER=""
if [ -n "$EXIST" ]; then
  echo ">> order already exists: $EXIST (nothing created)"
  ORDER="$EXIST"
else
  BODY=$(python3 - "$ITEM" "$WH" "$CUST" "$COMPANY" "$REF" <<'PY'
import json, sys, datetime
item, wh, cust, company, ref = sys.argv[1:6]
today = datetime.date.today()
due = today + datetime.timedelta(days=7)
doc = {
    "doctype": "Sales Order",
    "customer": cust,
    "company": company,
    "transaction_date": today.isoformat(),
    "delivery_date": due.isoformat(),
    "po_no": ref,                      # external reference (visible on print)
    # "custom_external_order_ref": ref,  # use this instead if you added the unique custom field
    "items": [{
        "item_code": item,
        "qty": 1,
        "warehouse": wh,
        "delivery_date": due.isoformat(),
    }],
}
print(json.dumps(doc))
PY
)
  call "3d) create draft Sales Order" POST "/api/resource/Sales%20Order" "$BODY"
  ORDER=$(jget "$LAST_BODY" "data.name")
fi

if [ -z "$ORDER" ]; then
  echo "!! Order was not created. Read the response above (417 = validation error, see section 8)."
  exit 3
fi

echo ">> order: $ORDER  (docstatus $(jget "$LAST_BODY" "data.docstatus"))  grand_total $(jget "$LAST_BODY" "data.grand_total")"

if [ "$SUBMIT" = "1" ]; then
  call "3e) submit the order" PUT "/api/resource/Sales%20Order/$(enc "$ORDER")" '{"docstatus":1}'
  echo ">> after submit, docstatus = $(jget "$LAST_BODY" "data.docstatus")"
  call "3f) re-read Bin after submit" GET \
    "/api/resource/Bin?filters=$(enc "[[\"item_code\",\"=\",\"$ITEM\"],[\"warehouse\",\"=\",\"$WH\"]]")&fields=$(enc '["warehouse","actual_qty","projected_qty","reserved_qty"]')"
else
  echo ">> left as DRAFT (nothing reserved). Rerun with SUBMIT=1 to test submit."
fi

echo
echo "------------------------------------------------------------------"
echo " Cleanup:"
echo "   cancel:  curl -sS -X PUT \"$ERP_BASE/api/resource/Sales%20Order/$ORDER\" \\"
echo "              -H \"Authorization: token \$ERP_KEY:\$ERP_SECRET\" \\"
echo "              -H 'Content-Type: application/json' -d '{\"docstatus\":2}'"
echo "   delete:  curl -sS -X DELETE \"$ERP_BASE/api/resource/Sales%20Order/$ORDER\" \\"
echo "              -H \"Authorization: token \$ERP_KEY:\$ERP_SECRET\""
echo "------------------------------------------------------------------"
echo " done."
```

---

## ١٢) حاجات **مش مضمونة** في النسخة دي — اقرأها قبل ما تعتمد على المستند

المستند مبني على السورس الرسمي للنسخ المذكورة، لكن فيه حاجات بتعتمد على **إعدادات جهازك** أو على سلوك مش مقفول في السورس. دي قايمتها صريحة:

1. **شكل الـbody في الأخطاء.** `exc_type` و`exception` بيظهروا بس لو "Allow Error Traceback" مفعّل في System Settings وللمستخدم صلاحية system user. على إنتاج كتير بيتقفلوا، فممكن تلاقي `_server_messages` بس. اعتمد على كود الـHTTP.
2. **الـ`{"data": ...}` envelope.** ده من `frappe/api/__init__.py` في النسخة دي. لو عندك custom app بيعدّل الردود أو نسخة مختلفة، أكده بالسكربت (الخطوة ١).
3. **`rate` المتحسب تلقائي.** بيعتمد على `selling_price_list` الافتراضي، وعلى Item Price وPricing Rules عندك. الرقم اللي بيرجع في `rate` هو الحقيقة، مش اللي في المستند.
4. **الضرايب.** `taxes_and_charges` مش مضمون يتحسب لوحده. لازم تتأكد بنفسك إن `grand_total` اللي راجع من ERPNext هو نفس الرقم اللي عرضته للعميل. لو مختلف، **متعتمدش الأوردر**.
5. **Stock Reservation Entry.** الميزة دي مقفولة افتراضيًا في Stock Settings (`enable_stock_reservation = 0`). يعني على أغلب الأجهزة **مفيش حجز فعلي للكمية**، واللي بيحصل هو `reserved_qty` في Bin بس. اتأكد من الإعداد عندك.
6. **الصلاحيات.** `Item Price` مش مقروء لـ`Sales User` في النسخة دي (شوف ٢.٢). وأي **User Permission** (مثلاً المستخدم محدود على مخزن أو شركة) بيغيّر النتايج أو بيرجع 403 — ده إعداد جهازك مش سلوك النسخة.
7. **`Content-Type` في الـwebhook.** ERPNext مش بيبعت `application/json` تلقائيًا؛ بيبعت التوقيع + الهيدرز اللي انت ضفتها. لو محتاجه، ضيفه في `webhook_headers`.
8. **`po_no` مش unique.** الحماية الحقيقية من التكرار محتاجة حقل مخصص بـUnique (٧.٢).
9. **الـbase URL.** لو ERPNext ورا reverse proxy على subpath (مثلاً `https://example.com/erp`)، لازم `ERP_BASE` يشيل الـsubpath.
10. **أسماء الحقول في نسخة معدّلة.** أي **Property Setter** أو **Custom Field** أو تخصيص عندك ممكن يغيّر إلزامية حقل أو يضيف حقل. اللي في المستند هو الافتراضي في `v15.129.3`.
11. **الأدوار الافتراضية** في الجداول فوق هي أدوار ERPNext الأصلية. لو حد عدّل Role Permissions عندك، الجداول دي مش هتنطبق.
12. **مفيش bench حقيقي اتجرب عليه وقت كتابة المستند.** الأمثلة كلها من السورس، والتحقق النهائي هو السكربت في القسم ١١.

---

## ١٣) المصادر (نفس الـtags)

- `https://github.com/frappe/frappe/blob/v15.132.0/frappe/api/v1.py`
- `https://github.com/frappe/frappe/blob/v15.132.0/frappe/api/__init__.py`
- `https://github.com/frappe/frappe/blob/v15.132.0/frappe/client.py`
- `https://github.com/frappe/frappe/blob/v15.132.0/frappe/auth.py`
- `https://github.com/frappe/frappe/blob/v15.132.0/frappe/utils/response.py`
- `https://github.com/frappe/frappe/blob/v15.132.0/frappe/app.py`
- `https://github.com/frappe/frappe/blob/v15.132.0/frappe/exceptions.py`
- `https://github.com/frappe/frappe/blob/v15.132.0/frappe/model/document.py`
- `https://github.com/frappe/frappe/blob/v15.132.0/frappe/core/doctype/user/user.js`
- `https://github.com/frappe/frappe/blob/v15.132.0/frappe/integrations/doctype/webhook/webhook.py`
- `https://github.com/frappe/frappe/blob/v15.132.0/frappe/integrations/doctype/webhook/__init__.py`
- `https://github.com/frappe/erpnext/blob/v15.129.3/erpnext/selling/doctype/sales_order/sales_order.json`
- `https://github.com/frappe/erpnext/blob/v15.129.3/erpnext/selling/doctype/sales_order/sales_order.py`
- `https://github.com/frappe/erpnext/blob/v15.129.3/erpnext/selling/doctype/sales_order_item/sales_order_item.json`
- `https://github.com/frappe/erpnext/blob/v15.129.3/erpnext/selling/doctype/customer/customer.json`
- `https://github.com/frappe/erpnext/blob/v15.129.3/erpnext/stock/doctype/item/item.json`
- `https://github.com/frappe/erpnext/blob/v15.129.3/erpnext/stock/doctype/item_price/item_price.json`
- `https://github.com/frappe/erpnext/blob/v15.129.3/erpnext/stock/doctype/bin/bin.json`
- `https://github.com/frappe/erpnext/blob/v15.129.3/erpnext/stock/doctype/bin/bin.py`
- `https://github.com/frappe/erpnext/blob/v15.129.3/erpnext/stock/doctype/stock_settings/stock_settings.json`
- `https://github.com/frappe/erpnext/blob/v15.129.3/erpnext/stock/utils.py`
- `https://github.com/frappe/erpnext/blob/v15.129.3/erpnext/controllers/accounts_controller.py`
- `https://github.com/frappe/erpnext/blob/v15.129.3/erpnext/controllers/selling_controller.py`

---

**آخر تحديث للمستند:** ٢٢ ديسمبر ٢٠٢٦ — frappe 15.132.0 / erpnext 15.129.3.
