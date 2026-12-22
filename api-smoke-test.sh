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
