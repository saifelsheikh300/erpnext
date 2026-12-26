#!/usr/bin/env bash
# يركّب Flow (الـAI بتاع frappe v16) جوه frappe v15. آمن لو اتشغّل أكتر من مرة.
# الاستخدام: bash customizations/install_flow.sh <site> [bench-dir]
set -euo pipefail

SITE="${1:?usage: install_flow.sh <site> [bench-dir]}"
BENCH_DIR="${2:-$HOME/frappe/frappe-bench}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# كوميت frappe v16 المثبّت اللي بناخد منه flow
V16_SHA="${FLOW_V16_SHA:-1e59ebb8121933131de8bea83d58e8e6c80ac43b}"

say() { printf '\n==> %s\n' "$*"; }
warn() { printf '\n⚠ %s\n' "$*" >&2; }
ok() { printf '  ✔ %s\n' "$*"; }

cd "$BENCH_DIR"

if [ ! -d apps/frappe/frappe ]; then
  warn "مفيش apps/frappe جوه $BENCH_DIR"; exit 1
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

say "تنزيل frappe v16 ($V16_SHA)"
if ! curl -fsSL -o "$TMP/f16.zip" "https://codeload.github.com/frappe/frappe/zip/$V16_SHA"; then
  warn "مش قادر أنزّل frappe v16 — flow مش هيتسطّب"; exit 1
fi
python3 -m zipfile -e "$TMP/f16.zip" "$TMP/x" >/dev/null
F="$(ls -d "$TMP"/x/*/ | head -1)"
F="${F%/}"
[ -d "$F/frappe/flow" ] || { warn "الأرشيف مش فيه frappe/flow"; exit 1; }
ok "المصدر جاهز"

say "نسخ ملفات flow"
rm -rf apps/frappe/frappe/flow
cp -a "$F/frappe/flow" apps/frappe/frappe/flow
mkdir -p apps/frappe/frappe/www
rm -rf apps/frappe/frappe/www/flow
cp -a "$F/frappe/www/flow" apps/frappe/frappe/www/flow
cp -a "$F/frappe/api/discovery.py" apps/frappe/frappe/api/discovery.py
mkdir -p apps/frappe/ui/island
cp -a "$F/ui/island/host.js" apps/frappe/ui/island/host.js
cp -a "$F/frappe/public/js/flow_launcher.bundle.js" apps/frappe/frappe/public/js/flow_launcher.bundle.js
ok "flow + www/flow + discovery + host + launcher"

M="apps/frappe/frappe/modules.txt"
if [ -s "$M" ] && [ -n "$(tail -c1 "$M")" ]; then echo >> "$M"; fi
grep -qxF "Flow" "$M" || echo "Flow" >> "$M"
ok "موديول Flow مسجل"

say "flow_harness"
SP="$(ls -d env/lib/python*/site-packages | head -1)"
rm -rf "$SP/flow_harness"
cp -a "$F/flow/harness/src/flow_harness" "$SP/"
ok "flow_harness في $SP"

say "شيم frappe v15"
if ! grep -q "flow backport shim" apps/frappe/frappe/utils/safe_exec.py; then
cat >> apps/frappe/frappe/utils/safe_exec.py <<'PYSAFE'


# ---- flow backport shim (helpers flow imports from frappe v16) ----
def get_module_properties(module, filter_method):
    data = {}
    for key, obj in module.__dict__.items():
        if key.startswith("_"):
            continue
        if filter_method(obj):
            data[key] = obj
    return data


SAFE_EXCEPTIONS = get_module_properties(
    frappe.exceptions, lambda obj: inspect.isclass(obj) and issubclass(obj, Exception)
)

SAFE_ORJSON = NamespaceDict(loads=json.loads, dumps=json.dumps)


def _compile_code(script, filename, mode="exec"):
    return compile_restricted(script, filename=filename, mode=mode)
PYSAFE
fi
if ! grep -q "_print_format_doc_or_none" apps/frappe/frappe/utils/print_utils.py; then
cat >> apps/frappe/frappe/utils/print_utils.py <<'PYSHIM'


def _print_format_doc_or_none(print_format, doctype=None):
    default = frappe.get_meta(doctype).default_print_format if doctype else None
    print_format = print_format or default
    if not print_format or print_format == "Standard":
        return None
    try:
        return frappe.get_cached_doc("Print Format", print_format)
    except frappe.DoesNotExistError:
        frappe.clear_last_message()
        return None
PYSHIM
fi
python3 -m py_compile apps/frappe/frappe/utils/safe_exec.py apps/frappe/frappe/utils/print_utils.py
ok "الشيم اتظبط"

say "hooks"
python3 - <<'PYHOOKS'
import io
p = 'apps/frappe/frappe/hooks.py'
s = io.open(p, encoding='utf-8').read()
add = []
if 'frappe.flow.launcher.add_to_page' not in s:
    add.append('after_request = (after_request or []) + ["frappe.flow.launcher.add_to_page"]')
if 'flow_nav_button.js' not in s:
    add.append('app_include_js = (app_include_js or []) + ["/assets/frappe/js/flow_nav_button.js"]')
if add:
    io.open(p, 'w', encoding='utf-8').write(s.rstrip() + '\n\n' + '\n'.join(add) + '\n')
print('HOOKS', add)
PYHOOKS
ok "after_request + app_include_js"

say "زرار الديسك"
cp "$HERE/frappe_flow/flow_nav_button.js" apps/frappe/frappe/public/js/flow_nav_button.js
ok "flow_nav_button.js"

say "مكتبات بايثون"
env/bin/pip install -q httpx pdfplumber python-docx sqlite-vec orjson redis fastapi uvicorn
ok "المكتبات اتثبتت"

say "واجهة flow المبنية"
mkdir -p sites/assets/frappe/dist/flow
cp -a "$HERE"/frappe_flow/dist/. sites/assets/frappe/dist/flow/
HERE="$HERE" python3 - <<'PYASSETS'
import json, os
keys = json.load(open(os.path.join(os.environ['HERE'], 'frappe_flow/assets_keys.json')))
keys = {k: v for k, v in keys.items() if k.startswith('frappe.flow.')}
p = 'sites/assets/assets.json'
d = json.load(open(p)) if os.path.exists(p) else {}
d.update(keys)
json.dump(d, open(p, 'w'), indent=1)
print('ASSETS', keys)
PYASSETS
ok "الواجهة ومفاتيح assets.json"

say "بناء وmigrate"
bench build >/tmp/flow_build.log 2>&1 || warn "bench build رجّع تحذير (شوف /tmp/flow_build.log)"
bench --site "$SITE" migrate >/tmp/flow_migrate.log 2>&1 || { warn "migrate فشل (شوف /tmp/flow_migrate.log)"; exit 1; }
sudo systemctl restart erpnext >/dev/null 2>&1 || true
ok "تم"

echo
echo "  Flow جاهز على $SITE — افتح /flow أو زرار Flow في شريط الديسك."
echo "  المفتاح: Flow Settings → Providers، أو /flow → Choose a provider → Gemini."
