#!/usr/bin/env bash
# ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ±ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¨ ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ¹ÃÂÃÂÃÂÃÂ¯ (Flow ÃÂÃÂ¢ÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂAI ÃÂÃÂÃÂÃÂ¨ÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ¹ frappe v16) ÃÂÃÂÃÂÃÂ¬ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ frappe v15. ÃÂÃÂÃÂÃÂ¢ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂ´ÃÂÃÂÃÂÃÂºÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ£ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂ± ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ±ÃÂÃÂÃÂÃÂ©.
# ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂ®ÃÂÃÂÃÂÃÂ¯ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ: bash customizations/install_flow.sh <site> [bench-dir]
set -euo pipefail

SITE="${1:?usage: install_flow.sh <site> [bench-dir]}"
BENCH_DIR="${2:-$HOME/frappe/frappe-bench}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂª frappe v16 ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ«ÃÂÃÂÃÂÃÂ¨ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂª ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ¨ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ®ÃÂÃÂÃÂÃÂ¯ ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ flow
V16_SHA="${FLOW_V16_SHA:-1e59ebb8121933131de8bea83d58e8e6c80ac43b}"

# ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ¨ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¸ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ± ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂ®ÃÂÃÂÃÂÃÂ¯ÃÂÃÂÃÂÃÂ ÃÂÃÂ¢ÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ­ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¯ ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂºÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ± ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ.
# ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ£ÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ¡ ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¯ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ®ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ© (flow, Flow Provider, Flow Settings) ÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¶ÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ²ÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ.
FLOW_LABEL="${FLOW_LABEL:-ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ¹ÃÂÃÂÃÂÃÂ¯ ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ°ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ}"

say() { printf '\n==> %s\n' "$*"; }
warn() { printf '\nÃÂÃÂ¢ÃÂÃÂÃÂÃÂ  %s\n' "$*" >&2; }
ok() { printf '  ÃÂÃÂ¢ÃÂÃÂÃÂÃÂ %s\n' "$*"; }

cd "$BENCH_DIR"

if [ ! -d apps/frappe/frappe ]; then
  warn "ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ´ apps/frappe ÃÂÃÂÃÂÃÂ¬ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ $BENCH_DIR"; exit 1
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

say "ÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ²ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ frappe v16 ($V16_SHA)"
if ! curl -fsSL -o "$TMP/f16.zip" "https://codeload.github.com/frappe/frappe/zip/$V16_SHA"; then
  warn "ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ´ ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ¯ÃÂÃÂÃÂÃÂ± ÃÂÃÂÃÂÃÂ£ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ²ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ frappe v16 ÃÂÃÂ¢ÃÂÃÂÃÂÃÂ flow ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ´ ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂ·ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¨"; exit 1
fi
python3 -m zipfile -e "$TMP/f16.zip" "$TMP/x" >/dev/null
F="$(ls -d "$TMP"/x/*/ | head -1)"
F="${F%/}"
[ -d "$F/frappe/flow" ] || { warn "ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ£ÃÂÃÂÃÂÃÂ±ÃÂÃÂÃÂÃÂ´ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ´ ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ frappe/flow"; exit 1; }
ok "ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂµÃÂÃÂÃÂÃÂ¯ÃÂÃÂÃÂÃÂ± ÃÂÃÂÃÂÃÂ¬ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ²"

say "ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂ® ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂª flow"
rm -rf apps/frappe/frappe/flow
cp -a "$F/frappe/flow" apps/frappe/frappe/flow
mkdir -p apps/frappe/frappe/www
rm -rf apps/frappe/frappe/www/flow
cp -a "$F/frappe/www/flow" apps/frappe/frappe/www/flow
cp -a "$F/frappe/api/discovery.py" apps/frappe/frappe/api/discovery.py
mkdir -p apps/frappe/ui/island
cp -a "$F/ui/island/host.js" apps/frappe/ui/island/host.js
cp -a "$F/frappe/public/js/flow_launcher.bundle.js" apps/frappe/frappe/public/js/flow_launcher.bundle.js
mkdir -p apps/frappe/frappe/public/images
cp -a "$F/frappe/public/images/flow.png" apps/frappe/frappe/public/images/flow.png
cat > apps/frappe/frappe/public/images/flow_icon.svg <<'SVGICON'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32" width="32" height="32">
  <rect width="32" height="32" rx="8" fill="#1f1f1f"/>
  <path d="M10 13.2c0-1.8 1.5-3.2 3.3-3.2h5.4c1.8 0 3.3 1.4 3.3 3.2v4.4c0 1.8-1.5 3.2-3.3 3.2h-4.1l-3.6 2.7v-2.9c-.6-.6-1-1.4-1-2.3v-5.1Z" fill="#ffffff"/>
</svg>
SVGICON
ok "flow + www/flow + discovery + host + launcher + ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¬ÃÂÃÂÃÂÃÂ"

M="apps/frappe/frappe/modules.txt"
if [ -s "$M" ] && [ -n "$(tail -c1 "$M")" ]; then echo >> "$M"; fi
grep -qxF "Flow" "$M" || echo "Flow" >> "$M"
ok "ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¯ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ Flow ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂ¬ÃÂÃÂÃÂÃÂ"

say "flow_harness"
SP="$(ls -d env/lib/python*/site-packages | head -1)"
rm -rf "$SP/flow_harness"
cp -a "$F/flow/harness/src/flow_harness" "$SP/"
ok "flow_harness ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ $SP"

say "ÃÂÃÂÃÂÃÂ´ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ frappe v15"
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
ok "ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ´ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂ¸ÃÂÃÂÃÂÃÂ¨ÃÂÃÂÃÂÃÂ·"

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
if 'frappe.flow.v15_install.post_install' not in s:
    add.append('after_migrate = (after_migrate or []) + ["frappe.flow.v15_install.post_install"]')
if 'sidebar_smooth.css' not in s:
    add.append('app_include_css = (app_include_css or []) + ["/assets/frappe/css/sidebar_smooth.css"]')
if add:
    io.open(p, 'w', encoding='utf-8').write(s.rstrip() + '\n\n' + '\n'.join(add) + '\n')
print('HOOKS', add)
PYHOOKS
ok "after_request + app_include_js + after_migrate + app_include_css"

say "ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ¹ÃÂÃÂÃÂÃÂ¯ + ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ¬ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂª"
cat > apps/frappe/frappe/flow/v15_install.py <<PYV15
# -*- coding: utf-8 -*-
# ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ¹ÃÂÃÂÃÂÃÂ¯ ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¸ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ± + ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¯ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂ. ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¨ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ«ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ¯ÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ¨ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂ¹ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ install_flow.shÃÂÃÂÃÂÃÂ
# ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ flow_nav_button.js ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂµÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ­ÃÂÃÂÃÂÃÂ© /flow ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ¬ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂ·ÃÂÃÂÃÂÃÂ± ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ­ÃÂÃÂÃÂÃÂ¯ ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ±ÃÂÃÂÃÂÃÂ¨ÃÂÃÂÃÂÃÂª.
import frappe

FLOW_LABEL = u"$FLOW_LABEL"
FLOW_WORKSPACE = "Flow"
FLOW_PARENT = "Integrations"


def post_install():
    """ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ±ÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂ¨ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ³ Flow ÃÂÃÂÃÂÃÂ¨ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¸ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ± ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ­ÃÂÃÂÃÂÃÂ·ÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ¬ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂª ÃÂÃÂÃÂÃÂ¨ÃÂÃÂÃÂÃÂ¯ÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¨ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ¨ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¯ ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ."""
    out = {"label": FLOW_LABEL}
    try:
        if frappe.db.exists("Workspace", FLOW_WORKSPACE):
            ws = frappe.get_doc("Workspace", FLOW_WORKSPACE)
            changed = False
            if ws.label != FLOW_LABEL:
                ws.label = FLOW_LABEL
                changed = True
            if ws.title != FLOW_LABEL:
                ws.title = FLOW_LABEL
                changed = True
            if frappe.db.exists("Workspace", FLOW_PARENT) and ws.get("parent_page") != FLOW_PARENT:
                ws.parent_page = FLOW_PARENT
                changed = True
            if ws.get("sequence_id") != 99:
                ws.sequence_id = 99
                changed = True
            if ws.is_hidden:
                ws.is_hidden = 0
                changed = True
            if not ws.public:
                ws.public = 1
                changed = True
            if changed:
                ws.flags.ignore_links = True
                ws.save(ignore_permissions=True)
            out["workspace"] = ws.name
            out["parent_page"] = ws.get("parent_page")
        # ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂ±ÃÂÃÂÃÂÃÂ¬ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ©: ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ migrate ÃÂÃÂÃÂÃÂ£ÃÂÃÂÃÂÃÂ¹ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ¯ ÃÂÃÂÃÂÃÂ¶ÃÂÃÂÃÂÃÂ¨ÃÂÃÂÃÂÃÂ· ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¨ÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¥ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¬ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ²ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¹ÃÂÃÂÃÂÃÂ±ÃÂÃÂÃÂÃÂ¨ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ© ÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¶ÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ¸ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ±ÃÂÃÂÃÂÃÂ©
        try:
            name = frappe.db.get_value(
                "Translation", {"source_text": "Flow", "language": "ar"}
            )
            if name:
                tr = frappe.get_doc("Translation", name)
                if tr.translated_text != FLOW_LABEL:
                    tr.translated_text = FLOW_LABEL
                    tr.save(ignore_permissions=True)
            else:
                tr = frappe.new_doc("Translation")
                tr.language = "ar"
                tr.source_text = "Flow"
                tr.translated_text = FLOW_LABEL
                tr.save(ignore_permissions=True)
            from frappe.translate import clear_cache

            clear_cache()
            out["translation"] = FLOW_LABEL
        except Exception as e:
            out["translation_error"] = str(e)[:200]
        frappe.db.commit()
    except Exception:
        frappe.log_error(frappe.get_traceback(), "flow v15 post_install")
        out["error"] = frappe.get_traceback()[-500:]
    return out
PYV15
python3 -m py_compile apps/frappe/frappe/flow/v15_install.py
ok "v15_install.py"

say "ÃÂÃÂÃÂÃÂµÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ­ÃÂÃÂÃÂÃÂ© /flow: ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¬ÃÂÃÂÃÂÃÂ ERPNext + ÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ¨ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂª ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ"
cat > "$TMP/flow_header.html" <<HDR
<div class="flow-topbar" dir="rtl">
<a class="flow-brand" href="/app"><img src="/assets/erpnext/images/erpnext-logo.svg" alt="ERPNext" onerror="this.onerror=null;this.src='/assets/frappe/images/frappe-framework-logo.svg'"><span>$FLOW_LABEL</span></a>
<nav class="flow-tabs">
<a class="active" href="/flow">ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ­ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ¯ÃÂÃÂÃÂÃÂ«ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂª</a>
<a href="/app/flow-agent">ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ¡</a>
<a href="/app/flow-knowledge-base">ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¹ÃÂÃÂÃÂÃÂ±ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ©</a>
<a href="/app/flow-settings">ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¥ÃÂÃÂÃÂÃÂ¹ÃÂÃÂÃÂÃÂ¯ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ¯ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂª</a>
</nav>
<a class="flow-close" href="/app" title="ÃÂÃÂÃÂÃÂ±ÃÂÃÂÃÂÃÂ¬ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¹ ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¯ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂ">ÃÂÃÂ¢ÃÂÃÂÃÂÃÂ</a>
</div>
HDR
HDR_FILE="$TMP/flow_header.html" FLOW_LABEL="$FLOW_LABEL" python3 - <<'PYHTML'
import io, os

p = 'apps/frappe/frappe/www/flow/index.html'
s = io.open(p, encoding='utf-8').read()
label = os.environ['FLOW_LABEL']
hdr = io.open(os.environ['HDR_FILE'], encoding='utf-8').read().strip()

style = """
\t\t<style>
\t\t\thtml, body { height: 100%; margin: 0; overflow: hidden; }
\t\t\t#app { height: calc(100vh - 52px); }
\t\t\t.flow-topbar { display: flex; align-items: center; gap: 14px; height: 52px; padding: 0 14px;
\t\t\t\tbackground: #fff; border-bottom: 1px solid var(--gray-200, #e2e2e2);
\t\t\t\tfont-family: Inter, system-ui, -apple-system, sans-serif; font-size: 13px; box-sizing: border-box; }
\t\t\t.flow-brand { display: flex; align-items: center; gap: 8px; text-decoration: none;
\t\t\t\tcolor: var(--ink-gray-9, #171717); font-weight: 600; }
\t\t\t.flow-brand img { height: 24px; width: auto; display: block; }
\t\t\t.flow-tabs { display: flex; gap: 4px; margin-inline-start: 10px; }
\t\t\t.flow-tabs a { padding: 6px 12px; border-radius: 8px; text-decoration: none;
\t\t\t\tcolor: var(--ink-gray-6, #525252); white-space: nowrap; }
\t\t\t.flow-tabs a:hover { background: var(--gray-100, #f4f4f4); color: var(--ink-gray-9, #171717); }
\t\t\t.flow-tabs a.active { background: var(--gray-200, #ededed); color: var(--ink-gray-9, #171717); font-weight: 600; }
\t\t\t.flow-close { margin-inline-start: auto; color: var(--ink-gray-5, #8d8d8d);
\t\t\t\ttext-decoration: none; font-size: 16px; padding: 2px 8px; border-radius: 6px; }
\t\t\t.flow-close:hover { background: var(--gray-100, #f4f4f4); color: var(--ink-gray-9, #171717); }
\t\t</style>
"""

if 'flow-topbar' not in s:
    s = s.replace('<body>', '<body>\n' + hdr + '\n', 1)
if 'flow-topbar' in s and '.flow-topbar {' not in s:
    s = s.replace('</head>', style + '\t</head>', 1)
s = s.replace('<title>Flow</title>', '<title>' + label + '</title>')
s = s.replace('alt="Flow"', 'alt="' + label + '"')
io.open(p, 'w', encoding='utf-8').write(s)
print('HTML topbar:', 'flow-topbar' in s, '| title:', '<title>' + label in s)
PYHTML
ok "index.html ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂ¸ÃÂÃÂÃÂÃÂ¨ÃÂÃÂÃÂÃÂ·"

say "ÃÂÃÂÃÂÃÂ²ÃÂÃÂÃÂÃÂ±ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ± ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¯ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂ"
cat > apps/frappe/frappe/public/js/flow_nav_button.js <<'PYNAVJS'
// Adds the assistant's launcher button to the Desk navbar: Flow's own logo with a small label
// under it, placed right next to the ERPNext logo so it shows on every /app page. Flow's launcher
// (from frappe v16) opens the side panel on a click on any [data-flow-toggle] element, so this
// only has to place the button and keep it there across Desk route changes.
(function () {
  var LABEL = "__FLOW_LABEL__";
  var LOGO = "/assets/frappe/images/flow_icon.svg";

  function build() {
    var li = document.createElement("li");
    li.className = "nav-item flow-nav-item";
    li.style.cssText = "list-style:none;margin-inline-start:4px;margin-inline-end:10px";
    var btn = document.createElement("button");
    btn.type = "button";
    btn.className = "btn-reset nav-link";
    btn.setAttribute("data-flow-toggle", "");
    btn.setAttribute("title", LABEL + " (Ctrl+I)");
    btn.setAttribute("aria-label", LABEL);
    btn.style.cssText =
      "display:flex;flex-direction:column;align-items:center;justify-content:center;" +
      "gap:1px;padding:2px 8px;line-height:1";
    var icon = document.createElement("span");
    icon.style.cssText = "display:flex;align-items:center;justify-content:center;width:16px;height:16px";
    // one place for the icon: a thin line chat bubble in the Desk's own icon weight
    icon.innerHTML =
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 16 16" width="16" height="16" fill="none"' +
      ' stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"' +
      ' style="display:block"><path d="M4.5 3.5h7a2 2 0 0 1 2 2v3a2 2 0 0 1-2 2H8l-2.5 2v-2H4.5a2 2 0 0 1-2-2v-3a2 2 0 0 1 2-2Z"/></svg>';
    var label = document.createElement("span");
    label.textContent = LABEL;
    label.style.cssText = "font-size:9px;font-weight:500;white-space:nowrap";
    btn.appendChild(icon);
    btn.appendChild(label);
    li.appendChild(btn);
    return li;
  }

  function place() {
    var header = document.querySelector("header.navbar");
    if (!header) return false;
    var brand = header.querySelector("a.navbar-brand");
    if (!brand || !brand.parentNode) return false;
    if (header.querySelector(".flow-nav-item")) return true;
    brand.parentNode.insertBefore(build(), brand.nextSibling);
    return true;
  }

  function watch() {
    if (!place()) {
      setTimeout(watch, 300);
      return;
    }
    var header = document.querySelector("header.navbar");
    if (header) {
      new MutationObserver(place).observe(header, { childList: true, subtree: true });
    }
    // Desk swaps the whole header on some route changes; a slow tick keeps the button there.
    setInterval(place, 2000);
    if (window.frappe && frappe.router && frappe.router.on) {
      frappe.router.on("change", function () {
        setTimeout(place, 100);
      });
    }
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", watch);
  } else {
    watch();
  }
})();

// Focus the assistant's composer when its panel opens, and keep the Desk's own shortcuts
// (such as the Ctrl+G search) from taking what is typed inside the panel.
(function () {
  function host() {
    return document.querySelector("flow-launcher");
  }
  function composer() {
    var h = host();
    if (!h) return null;
    var island = h.querySelector(".frappe-island");
    var sr = island && island.shadowRoot;
    return sr ? sr.querySelector('[contenteditable="true"], textarea') : null;
  }
  function isOpen() {
    var h = host();
    var sr = h && h.shadowRoot;
    var panel = sr && sr.querySelector(".panel");
    return !!(panel && !panel.inert);
  }
  function focusComposer(tries) {
    if (!isOpen()) return;
    var c = composer();
    if (c) {
      var root = c.getRootNode();
      var active = (root && root.activeElement) || document.activeElement;
      if (active !== c) c.focus({ preventScroll: true });
      return;
    }
    if (tries > 0) setTimeout(function () { focusComposer(tries - 1); }, 150);
  }
  document.addEventListener("click", function (e) {
    var t = e.target && e.target.closest && e.target.closest("[data-flow-toggle]");
    if (t) setTimeout(function () { focusComposer(16); }, 60);
  }, true);
  document.addEventListener("keydown", function (e) {
    if ((e.ctrlKey || e.metaKey) && (e.key === "i" || e.key === "I")) {
      setTimeout(function () { focusComposer(16); }, 60);
    }
  }, true);
  var timer = setInterval(function () {
    var h = host();
    if (!h) return;
    clearInterval(timer);
    h.addEventListener("keydown", function (e) { e.stopPropagation(); }, false);
  }, 500);
})();
PYNAVJS
sed -i "s|__FLOW_LABEL__|$FLOW_LABEL|" apps/frappe/frappe/public/js/flow_nav_button.js
grep -q "$FLOW_LABEL" apps/frappe/frappe/public/js/flow_nav_button.js
ok "flow_nav_button.js (ÃÂÃÂÃÂÃÂ¬ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¨ ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¬ÃÂÃÂÃÂÃÂ)"

say "sidebar menus: smooth open"
mkdir -p apps/frappe/frappe/public/css
cat > apps/frappe/frappe/public/css/sidebar_smooth.css <<'CSSSMOOTH'
/* desk sidebar dropdowns slide down smoothly instead of popping open (same as 16) */
@keyframes eoSidebarOpen {
  from { max-height: 0; opacity: 0; }
  60%  { opacity: 1; }
  to   { max-height: 640px; opacity: 1; }
}
.sidebar-item-container > .sidebar-child-item.nested-container {
  overflow: hidden;
}
.sidebar-item-container > .sidebar-child-item.nested-container:not(.hidden) {
  animation: eoSidebarOpen .26s cubic-bezier(.2, .8, .2, 1);
}
@media (prefers-reduced-motion: reduce) {
  .sidebar-item-container > .sidebar-child-item.nested-container:not(.hidden) { animation: none; }
}
CSSSMOOTH
ok "sidebar_smooth.css"

say "ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂ¨ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂª ÃÂÃÂÃÂÃÂ¨ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ«ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ"
env/bin/pip install -q httpx pdfplumber python-docx sqlite-vec orjson redis fastapi uvicorn
ok "ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂ¨ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂª ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂ«ÃÂÃÂÃÂÃÂ¨ÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂª"

say "ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ¬ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ© flow ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¨ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ©"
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
ok "ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ¬ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ© ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ­ assets.json"

say "ÃÂÃÂÃÂÃÂ¨ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ¡ ÃÂÃÂÃÂÃÂmigrate"
bench build >/tmp/flow_build.log 2>&1 || warn "bench build ÃÂÃÂÃÂÃÂ±ÃÂÃÂÃÂÃÂ¬ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¹ ÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂ­ÃÂÃÂÃÂÃÂ°ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ± (ÃÂÃÂÃÂÃÂ´ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ /tmp/flow_build.log)"
say "flow server daemon"
if [ -d "$F/flow/harness" ]; then
  env/bin/pip install -q pyyaml python-multipart pillow markdownify textual pydantic > /tmp/flow_deps.log 2>&1 || warn "flow deps (see /tmp/flow_deps.log)"
  env/bin/pip install -q --ignore-requires-python "$F/flow/harness" > /tmp/flow_harness.log 2>&1 || warn "harness install (see /tmp/flow_harness.log)"
  tail -3 /tmp/flow_harness.log
fi
python3 - <<'PYCMDS'
import io
p = 'apps/frappe/frappe/commands/__init__.py'
s = io.open(p, encoding='utf-8').read()
if 'flow_commands' not in s:
    s = s.replace('commands = get_commands()', '''commands = get_commands()
try:
    from ..flow.commands import commands as flow_commands

    commands = commands + flow_commands
except Exception:
    pass''')
    io.open(p, 'w', encoding='utf-8').write(s)
print('CMD_PATCH', 'flow_commands' in io.open(p, encoding='utf-8').read())
PYCMDS
bench --site "$SITE" execute frappe.flow.daemon.lifecycle.provision_site 2>&1 | tail -2 || warn "provision failed"
bench flow-server setup 2>&1 | tail -8 || warn "flow-server setup failed"
bench flow-server status 2>&1 | tail -3 || warn "flow-server status failed"
ok "flow server"

bench --site "$SITE" migrate >/tmp/flow_migrate.log 2>&1 || { warn "migrate ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ´ÃÂÃÂÃÂÃÂ (ÃÂÃÂÃÂÃÂ´ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ /tmp/flow_migrate.log)"; exit 1; }
ok "migrate"

say "ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ"
bench --site "$SITE" execute frappe.flow.v15_install.post_install 2>&1 | tail -3 || warn "post_install ÃÂÃÂÃÂÃÂ±ÃÂÃÂÃÂÃÂ¬ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¹ ÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂ­ÃÂÃÂÃÂÃÂ°ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ±"
ok "post_install"
bench --site "$SITE" clear-cache >/dev/null 2>&1 || true

sudo systemctl restart erpnext >/dev/null 2>&1 || true
ok "ÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂ"

echo
echo "  $FLOW_LABEL ÃÂÃÂÃÂÃÂ¬ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ² ÃÂÃÂÃÂÃÂ¹ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ $SITE ÃÂÃÂ¢ÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂ­ /flow ÃÂÃÂÃÂÃÂ£ÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ²ÃÂÃÂÃÂÃÂ±ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ± $FLOW_LABEL ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ´ÃÂÃÂÃÂÃÂ±ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ· ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¯ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ³ÃÂÃÂÃÂÃÂ (ÃÂÃÂÃÂÃÂ¬ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¨ ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂ¬ÃÂÃÂÃÂÃÂ ERPNext)."
echo "  ÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂÃÂªÃÂÃÂÃÂÃÂ§ÃÂÃÂÃÂÃÂ­: Flow Settings ÃÂÃÂ¢ÃÂÃÂÃÂÃÂ ProvidersÃÂÃÂÃÂÃÂ ÃÂÃÂÃÂÃÂ£ÃÂÃÂÃÂÃÂ /flow ÃÂÃÂ¢ÃÂÃÂÃÂÃÂ Choose a provider ÃÂÃÂ¢ÃÂÃÂÃÂÃÂ Gemini."
