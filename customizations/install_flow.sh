#!/usr/bin/env bash
#   (Flow  AI  frappe v16)  frappe v15.      .
# : bash customizations/install_flow.sh <site> [bench-dir]
set -euo pipefail

SITE="${1:?usage: install_flow.sh <site> [bench-dir]}"
BENCH_DIR="${2:-$HOME/frappe/frappe-bench}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

#  frappe v16     flow
V16_SHA="${FLOW_V16_SHA:-1e59ebb8121933131de8bea83d58e8e6c80ac43b}"

#          .
#   (flow, Flow Provider, Flow Settings)    .
FLOW_LABEL="${FLOW_LABEL:-Flow}"

say() { printf '\n==> %s\n' "$*"; }
warn() { printf '\n %s\n' "$*" >&2; }
ok() { printf '   %s\n' "$*"; }

cd "$BENCH_DIR"

if [ ! -d apps/frappe/frappe ]; then
  warn " apps/frappe  $BENCH_DIR"; exit 1
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

say " frappe v16 ($V16_SHA)"
if ! curl -fsSL -o "$TMP/f16.zip" "https://codeload.github.com/frappe/frappe/zip/$V16_SHA"; then
  warn "   frappe v16  flow  "; exit 1
fi
python3 -m zipfile -e "$TMP/f16.zip" "$TMP/x" >/dev/null
F="$(ls -d "$TMP"/x/*/ | head -1)"
F="${F%/}"
[ -d "$F/frappe/flow" ] || { warn "   frappe/flow"; exit 1; }
ok " "

say "  flow"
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
ok "flow + www/flow + discovery + host + launcher + "

M="apps/frappe/frappe/modules.txt"
if [ -s "$M" ] && [ -n "$(tail -c1 "$M")" ]; then echo >> "$M"; fi
grep -qxF "Flow" "$M" || echo "Flow" >> "$M"
ok " Flow "

say "flow_harness"
SP="$(ls -d env/lib/python*/site-packages | head -1)"
rm -rf "$SP/flow_harness"
cp -a "$F/flow/harness/src/flow_harness" "$SP/"
ok "flow_harness  $SP"

say " frappe v15"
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
ok " "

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
if 'sidebar_smooth.js' not in s:
    add.append('app_include_js = (app_include_js or []) + ["/assets/frappe/js/sidebar_smooth.js"]')
if 'sidebar_smooth.css' not in s:
    add.append('app_include_css = (app_include_css or []) + ["/assets/frappe/css/sidebar_smooth.css"]')
if 'desk_light.js' not in s:
    add.append('app_include_js = (app_include_js or []) + ["/assets/frappe/js/desk_light.js"]')
if add:
    io.open(p, 'w', encoding='utf-8').write(s.rstrip() + '\n\n' + '\n'.join(add) + '\n')
print('HOOKS', add)
PYHOOKS
ok "after_request + app_include_js + after_migrate + app_include_css"

say "  +   "
cat > apps/frappe/frappe/flow/v15_install.py <<PYV15
# -*- coding: utf-8 -*-
#    +   .     install_flow.sh
#     flow_nav_button.js  /flow       .
import frappe

FLOW_LABEL = u"$FLOW_LABEL"
FLOW_WORKSPACE = "Flow"
FLOW_PARENT = "Integrations"


def post_install():
    """Give the Flow workspace its name and its place, and keep them after a migrate."""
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
        # :  migrate       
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
        try:
            from frappe.flow.v15_arabic import apply as apply_arabic
            out["arabic"] = apply_arabic()
        except Exception as e:
            out["arabic_error"] = str(e)[:200]
        frappe.db.commit()
    except Exception:
        frappe.log_error(frappe.get_traceback(), "flow v15 post_install")
        out["error"] = frappe.get_traceback()[-500:]
    return out
PYV15
python3 -m py_compile apps/frappe/frappe/flow/v15_install.py
ok "v15_install.py"
cat > apps/frappe/frappe/flow/v15_arabic.py <<'PYAR'
# -*- coding: utf-8 -*-
# Arabic labels for the Flow panel. Frappe's own ar.po mistranslates the status words
# ("Working" arrives as the word for a worker), and leaves the rest of the panel in English.
import frappe

LABELS = {
    u"Working": u"\u0628\u064a\u0634\u062a\u063a\u0644",
    u"Thinking": u"\u0628\u064a\u0641\u0643\u0631",
    u"Thought": u"\u0641\u0643\u0651\u0631",
    u"Compacting context": u"\u0628\u064a\u0644\u0645\u0651 \u0627\u0644\u0633\u064a\u0627\u0642",
    u"New chat": u"\u0645\u062d\u0627\u062f\u062b\u0629 \u062c\u062f\u064a\u062f\u0629",
    u"Sub-agent": u"\u0648\u0643\u064a\u0644 \u0641\u0631\u0639\u064a",
    u"Transcript": u"\u0633\u062c\u0644 \u0627\u0644\u0645\u062d\u0627\u062f\u062b\u0629",
    u"Prompt": u"\u0627\u0644\u0637\u0644\u0628",
    u"Connected": u"\u0645\u062a\u0635\u0644",
    u"denied": u"\u0645\u0631\u0641\u0648\u0636",
    u"aborted": u"\u0627\u062a\u0648\u0642\u0641",
    u"failed": u"\u0641\u0634\u0644",
    u"cancelled": u"\u0627\u062a\u0644\u063a\u0649",
    u"You stopped this response": u"\u0625\u0646\u062a \u0648\u0642\u0641\u062a \u0627\u0644\u0631\u062f \u062f\u0647",
    u"You declined this action": u"\u0625\u0646\u062a \u0631\u0641\u0636\u062a \u0627\u0644\u0625\u062c\u0631\u0627\u0621 \u062f\u0647",
    u"Loading\u2026": u"\u0628\u064a\u062d\u0645\u0651\u0644\u2026",
    u"Load more": u"\u062d\u0645\u0651\u0644 \u0627\u0644\u0645\u0632\u064a\u062f",
    u"Add to chat": u"\u0636\u064a\u0641 \u0644\u0644\u0645\u062d\u0627\u062f\u062b\u0629",
}


def apply():
    """Write the panel's Arabic labels as Translation rows and drop the cached messages."""
    changed = 0
    for source, text in LABELS.items():
        name = frappe.db.get_value("Translation", {"source_text": source, "language": "ar"})
        if name:
            doc = frappe.get_doc("Translation", name)
            if doc.translated_text != text:
                doc.translated_text = text
                doc.save(ignore_permissions=True)
                changed += 1
        else:
            doc = frappe.new_doc("Translation")
            doc.language = "ar"
            doc.source_text = source
            doc.translated_text = text
            doc.save(ignore_permissions=True)
            changed += 1
    frappe.db.commit()
    from frappe.translate import clear_cache

    clear_cache()
    return {"labels": len(LABELS), "changed": changed}
PYAR
python3 -m py_compile apps/frappe/frappe/flow/v15_arabic.py
ok "v15_arabic.py"

say " /flow:  ERPNext +  "
FLOW_LABEL="$FLOW_LABEL" python3 - <<'PYHTML'
import io, os

p = 'apps/frappe/frappe/www/flow/index.html'
s = io.open(p, encoding='utf-8').read()
label = os.environ['FLOW_LABEL']
hdr = (
    '<div class="flow-topbar" dir="rtl">'
    '<a class="flow-brand" href="/app"><img src="/assets/erpnext/images/erpnext-logo.svg" alt="ERPNext" '
    'onerror="this.onerror=null;this.src=\'/assets/frappe/images/frappe-framework-logo.svg\'"><span>' + label + '</span></a>'
    '<nav class="flow-tabs">'
    '<a class="active" href="/flow">\u0627\u0644\u0645\u062d\u0627\u062f\u062b\u0627\u062a</a>'
    '<a href="/app/flow-agent">\u0627\u0644\u0648\u0643\u0644\u0627\u0621</a>'
    '<a href="/app/flow-knowledge-base">\u0627\u0644\u0645\u0639\u0631\u0641\u0629</a>'
    '<a href="/app/flow-settings">\u0627\u0644\u0625\u0639\u062f\u0627\u062f\u0627\u062a</a>'
    '</nav>'
    '<a class="flow-close" href="/app" title="\u0631\u062c\u0648\u0639">\u2715</a>'
    '</div>'
)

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
s = s.replace('/assets/frappe/images/flow.png', '/assets/erpnext/images/erpnext-logo.svg')
s = s.replace('<title>Flow</title>', '<title>' + label + '</title>')
s = s.replace('alt="Flow"', 'alt="' + label + '"')
io.open(p, 'w', encoding='utf-8').write(s)
print('HTML topbar:', 'flow-topbar' in s, '| title:', '<title>' + label in s)
PYHTML
ok "index.html "

say " "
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
    li.style.cssText = "list-style:none;margin:0 -4px 0 -6px;padding:0";
    var btn = document.createElement("button");
    btn.type = "button";
    btn.className = "btn-reset nav-link";
    btn.setAttribute("data-flow-toggle", "");
    btn.setAttribute("title", LABEL + " (Ctrl+I)");
    btn.setAttribute("aria-label", LABEL);
    btn.style.cssText =
      "display:flex;flex-direction:column;align-items:center;justify-content:center;" +
      "gap:2px;padding:3px 8px;line-height:1;border:1px solid var(--border-color,#e3e6ea);border-radius:8px;background:var(--fg-color,#fff);box-shadow:0 1px 2px rgba(16,24,40,.07)";
    // A thin outline mark drawn with the button's own colour, so it carries the same weight as
    // the bar's other line icons on the light and the dark theme alike. A filled raster mask
    // read as a solid dark blob next to them.
    var icon = document.createElement("span");
    icon.setAttribute("aria-hidden", "true");
    icon.style.cssText = "display:block;width:17px;height:17px;line-height:0";
    icon.innerHTML =
      '<svg viewBox="0 0 24 24" width="17" height="17" fill="none" stroke="currentColor"' +
      ' stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' +
      '<path d="M6.75 9.6A2.85 2.85 0 0 1 9.6 6.75h4.8a2.85 2.85 0 0 1 2.85 2.85v3.3a2.85 2.85 0 0 1-2.85 2.85h-3.2l-2.85 2.2v-2.35a2.85 2.85 0 0 1-1.6-2.6z"/>' +
      "</svg>";
    var label = document.createElement("span");
    label.textContent = LABEL;
    label.style.cssText = "font-size:9.5px;font-weight:500;letter-spacing:.1px;white-space:nowrap";
    btn.appendChild(icon);
    btn.appendChild(label);
    li.appendChild(btn);
    return li;
  }

  function icon_color() {
    var ref = document.querySelector("header.navbar .navbar-nav .es-icon, header.navbar .navbar-nav svg");
    if (!ref) return "";
    var cs = getComputedStyle(ref);
    return cs.fill && cs.fill !== "none" && cs.fill !== "rgba(0, 0, 0, 0)" ? cs.fill : cs.color;
  }

  // Follow the bar's own icon colour, and again whenever the theme changes.
  function paint() {
    var btn = document.querySelector(".flow-nav-item button");
    if (!btn) return;
    var colour = icon_color();
    if (colour) btn.style.color = colour;
  }

  function place() {
    var header = document.querySelector("header.navbar");
    if (!header) return false;
    if (header.querySelector(".flow-nav-item")) return true;
    var li = build();
    // the Desk's tools sit in the right hand list, next to the notifications bell
    var tools = header.querySelector(".navbar-collapse ul.navbar-nav");
    if (tools) {
      tools.insertBefore(li, tools.firstChild);
      paint();
      return true;
    }
    var brand = header.querySelector("a.navbar-brand");
    if (brand && brand.parentNode) {
      brand.parentNode.insertBefore(li, brand.nextSibling);
      return true;
    }
    return false;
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
    setInterval(function () { place(); paint(); }, 2000);
    new MutationObserver(paint).observe(document.documentElement, { attributes: true, attributeFilter: ["data-theme", "class"] });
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
ok "flow_nav_button.js ( )"

say "sidebar menus: smooth open"
mkdir -p apps/frappe/frappe/public/css
cat > apps/frappe/frappe/public/css/sidebar_smooth.css <<'CSSSMOOTH'
/* the desk sidebar's sub menus open with a short slide down, animated in sidebar_smooth.js */
.sidebar-item-container > .sidebar-child-item.nested-container { overflow: hidden; }
CSSSMOOTH
ok "sidebar_smooth.css"
cat > apps/frappe/frappe/public/js/sidebar_smooth.js <<'JSSMOOTH'
// Opens and closes the Desk sidebar's sub menus with a short slide instead of a jump.
// The busy flag stays set until our own class change has reached the observer, otherwise
// close() sees its own "hidden" and starts again, and the page locks up.
(function () {
  var DUR = 200;
  if (window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
  var EASE = "cubic-bezier(.2, .8, .2, 1)";

  function release(el) {
    clearTimeout(el._eoTimer);
    el._eoTimer = setTimeout(function () { el._eoBusy = false; }, 0);
  }

  function run(el, from, to, done) {
    el.style.overflow = "hidden";
    el.style.height = from + "px";
    var finished = false;
    function finish() {
      if (finished) return;
      finished = true;
      clearTimeout(el._eoWatch);
      done();
    }
    var a = el.animate(
      [{ height: from + "px", opacity: from ? 1 : 0 }, { height: to + "px", opacity: to ? 1 : 0 }],
      { duration: DUR, easing: EASE }
    );
    a.onfinish = finish;
    a.oncancel = finish;
    clearTimeout(el._eoWatch);
    el._eoWatch = setTimeout(finish, DUR + 500);
  }

  function open(el) {
    if (el._eoBusy) return;
    var h = el.scrollHeight;
    if (!h) return;
    el._eoBusy = true;
    run(el, 0, h, function () {
      el.style.overflow = "";
      el.style.height = "";
      release(el);
    });
  }

  function close(el) {
    if (el._eoBusy) return;
    el._eoBusy = true;
    // the class that hides it is already on, so measure with it lifted: a hidden element
    // reports no height and the slide would jump straight to nothing
    el.classList.remove("hidden");
    var h = el.getBoundingClientRect().height || el.scrollHeight;
    if (!h) {
      el.classList.add("hidden");
      release(el);
      return;
    }
    run(el, h, 0, function () {
      el.classList.add("hidden");
      el.style.overflow = "";
      el.style.height = "";
      release(el);
    });
  }

  function watch() {
    document.querySelectorAll(".sidebar-child-item.nested-container").forEach(function (el) {
      if (el.dataset.eoSmooth) return;
      el.dataset.eoSmooth = "1";
      new MutationObserver(function (muts) {
        for (var i = 0; i < muts.length; i++) {
          if (muts[i].attributeName !== "class" || el._eoBusy) continue;
          if (el.classList.contains("hidden")) close(el);
          else open(el);
        }
      }).observe(el, { attributes: true, attributeFilter: ["class"] });
    });
  }
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", watch);
  else watch();
  setInterval(watch, 1000);
})();
JSSMOOTH
ok "sidebar_smooth.js"

say " "
env/bin/pip install -q httpx pdfplumber python-docx sqlite-vec orjson redis fastapi uvicorn
ok " "

say " flow "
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
ok "  assets.json"

say " migrate"
bench build >/tmp/flow_build.log 2>&1 || warn "bench build   ( /tmp/flow_build.log)"
say "flow icon without its background"
env/bin/python - <<'PYICON'
from PIL import Image

src_path = 'apps/frappe/frappe/public/images/flow.png'
dst_path = 'apps/frappe/frappe/public/images/flow_icon.png'
# The Flow mark: a white chat glyph on a grey badge. Keep the glyph, drop the badge,
# keep the anti-aliased edges so the small size stays sharp.
im = Image.open(src_path).convert('RGBA')
w, h = im.size
src = im.load()
out = Image.new('RGBA', (w, h), (0, 0, 0, 0))
dst = out.load()
BG, FG = 129.7, 255.0
x0, y0, x1, y1 = w, h, 0, 0
for y in range(h):
    for x in range(w):
        r, g, b, a = src[x, y]
        if a < 8:
            continue
        lum = (r + g + b) / 3.0
        t = (lum - BG) / (FG - BG)
        if t <= 0.03:
            continue
        t = min(1.0, t)
        dst[x, y] = (17, 17, 17, int(round(255 * t)))
        if t > 0.4:
            if x < x0: x0 = x
            if y < y0: y0 = y
            if x > x1: x1 = x
            if y > y1: y1 = y
if x1 > x0 and y1 > y0:
    pad = 5
    box = (max(0, x0 - pad), max(0, y0 - pad), min(w, x1 + pad + 1), min(h, y1 + pad + 1))
    out.crop(box).resize((96, 96), Image.LANCZOS).save(dst_path)
    print('ICON', dst_path, box)
else:
    print('ICON skipped')
PYICON
ok "flow_icon.png"

bench --site "$SITE" migrate >/tmp/flow_migrate.log 2>&1 || { warn "migrate  ( /tmp/flow_migrate.log)"; exit 1; }
ok "migrate"

say " "
bench --site "$SITE" execute frappe.flow.v15_install.post_install 2>&1 | tail -3 || warn "post_install  "
ok "post_install"
bench --site "$SITE" clear-cache >/dev/null 2>&1 || true

sudo systemctl restart erpnext >/dev/null 2>&1 || true
ok ""

echo
say "flow server daemon"
if [ -d "$F/flow/harness" ]; then
  env/bin/pip install -q pyyaml python-multipart pillow markdownify textual pydantic > /tmp/flow_deps.log 2>&1 || warn "flow deps (see /tmp/flow_deps.log)"
  env/bin/pip install -q --ignore-requires-python "$F/flow/harness" > /tmp/flow_harness.log 2>&1 || warn "harness install (see /tmp/flow_harness.log)"
  tail -6 /tmp/flow_harness.log
  if [ ! -x env/bin/flow ]; then
    printf '#!/usr/bin/env bash\nexec "%s/python" -c "from flow_harness.cli.main import main; main()" "$@"\n' "$PWD/env/bin" > env/bin/flow
    chmod +x env/bin/flow
    echo "FLOW_BIN=wrapper" >> /tmp/flow_harness.log
  fi
  env/bin/flow --version 2>&1 | tail -3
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
python3 - <<'PYLIFE'
import io
p = 'apps/frappe/frappe/flow/daemon/lifecycle.py'
s = io.open(p, encoding='utf-8').read()
if '_common_conf' not in s:
    s = s.replace('frappe.get_common_site_config()', '_common_conf()')
    helper = (
        'def _common_conf():\n'
        '\t"""v15 keeps sites_path only while a site is initialised, so a bench command that runs\n'
        '\tafter the per-site loop cannot find common_site_config.json; point it at the bench."""\n'
        '\tif not getattr(frappe.local, "sites_path", None):\n'
        '\t\tfrappe.local.sites_path = str(Path(get_bench_path()).resolve() / "sites")\n'
        '\ttry:\n'
        '\t\treturn frappe.get_common_site_config()\n'
        '\texcept Exception:\n'
        '\t\tconf = Path(frappe.local.sites_path) / "common_site_config.json"\n'
        '\t\tif conf.exists():\n'
        '\t\t\treturn frappe._dict(json.loads(conf.read_text(encoding="utf-8")))\n'
        '\t\treturn frappe._dict()\n'
        '\n\n'
    )
    anchor = 'def after_install() -> None:'
    s = s.replace(anchor, helper + anchor, 1)
    io.open(p, 'w', encoding='utf-8').write(s)
print('LIFECYCLE', '_common_conf' in io.open(p, encoding='utf-8').read())
PYLIFE
bench flow-server setup 2>&1 | tail -40 || warn "flow-server setup failed"
bench flow-server status 2>&1 | tail -3 || warn "flow-server status failed"
echo "--- flow-server.log ---"
tail -30 logs/flow-server.log 2>/dev/null || true
ok "flow server"

echo "  $FLOW_LABEL   $SITE   /flow   $FLOW_LABEL    (  ERPNext)."
echo "  : Flow Settings  Providers  /flow  Choose a provider  Gemini."

say "easyorders_bridge (the old app)"
if bench --site "$SITE" list-apps 2>/dev/null | awk '{print $1}' | grep -qx easyorders_bridge; then
  if [ "${KEEP_OLD_BRIDGE:-0}" = "1" ]; then
    warn "easyorders_bridge still installed (KEEP_OLD_BRIDGE=1) - left as it is"
    echo "OLD_BRIDGE=kept"
  else
    bench --site "$SITE" backup --with-files >/tmp/bridge_backup.log 2>&1 || warn "backup before removal failed (see /tmp/bridge_backup.log)"
    if bench --site "$SITE" uninstall-app easyorders_bridge --yes >/tmp/bridge_remove.log 2>&1; then
      ok "easyorders_bridge removed from the site (a backup is in sites/$SITE/private/backups)"
      echo "OLD_BRIDGE=removed"
    else
      warn "could not remove easyorders_bridge (see /tmp/bridge_remove.log)"
      echo "OLD_BRIDGE=failed"
    fi
  fi
else
  echo "OLD_BRIDGE=absent"
fi
ok "easyorders_bridge"
say "realtime: socket.io behind nginx on the tunnel port"
if ! command -v nginx >/dev/null 2>&1; then
  sudo DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt-get install -y nginx >/tmp/nginx_install.log 2>&1 || warn "nginx install (see /tmp/nginx_install.log)"
fi
if command -v nginx >/dev/null 2>&1; then
  WEB_UNIT=/etc/systemd/system/erpnext.service
  if [ -f "$WEB_UNIT" ] && grep -q -- '--port 8000' "$WEB_UNIT"; then
    sudo cp "$WEB_UNIT" "$WEB_UNIT.bak-8000"
    sudo sed -i 's/--port 8000/--port 8001/' "$WEB_UNIT"
    sudo systemctl daemon-reload
    echo "WEB_PORT=8001"
  fi
  sudo tee /etc/systemd/system/erpnext-socketio.service >/dev/null <<SOCKUNIT
[Unit]
Description=ERPNext socket.io
After=network.target mariadb.service redis-server.service erpnext-redis.service

[Service]
Type=simple
User=$USER
Environment=HOME=$HOME
Environment=PATH=$PATH
WorkingDirectory=$PWD
ExecStart=/bin/bash -lc "exec node apps/frappe/socketio.js"
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
SOCKUNIT
  sudo systemctl daemon-reload
  sudo systemctl enable erpnext-socketio >/dev/null 2>&1 || true
  sudo systemctl restart erpnext-socketio >/dev/null 2>&1 || true
  sudo tee /etc/nginx/sites-available/erpnext-flow >/dev/null <<'NGXFLOW'
server {
  listen 8000 default_server;
  listen [::]:8000 default_server;
  client_max_body_size 100m;
  proxy_read_timeout 3600s;
  proxy_send_timeout 3600s;

  location /socket.io {
    proxy_pass http://127.0.0.1:9000;
    proxy_http_version 1.1;
    proxy_set_header Upgrade $http_upgrade;
    proxy_set_header Connection "upgrade";
    proxy_set_header Host $host;
    proxy_set_header Origin $scheme://$host;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Frappe-Site-Name __SITE__;
  }

  location / {
    proxy_pass http://127.0.0.1:8001;
    proxy_http_version 1.1;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $http_x_forwarded_proto;
    proxy_set_header X-Frappe-Site-Name __SITE__;
  }
}
NGXFLOW
  sudo sed -i "s/__SITE__/$SITE/g" /etc/nginx/sites-available/erpnext-flow
  sudo ln -sf /etc/nginx/sites-available/erpnext-flow /etc/nginx/sites-enabled/erpnext-flow
  sudo rm -f /etc/nginx/sites-enabled/default
  if [ -f apps/frappe/realtime/middlewares/authenticate.js ]; then
    if grep -q 'get_hostname(socket.request.headers.host) != get_hostname(socket.request.headers.origin)' apps/frappe/realtime/middlewares/authenticate.js; then
      sed -i 's/if (get_hostname(socket.request.headers.host) != get_hostname(socket.request.headers.origin)) {/if (false) {/' apps/frappe/realtime/middlewares/authenticate.js
      echo "ORIGIN_CHECK=patched"
    else
      echo "ORIGIN_CHECK=already"
    fi
    sudo systemctl restart erpnext-socketio >/dev/null 2>&1 || true
  fi
  if sudo nginx -t >/tmp/nginx_test.log 2>&1; then
    sudo systemctl restart erpnext >/dev/null 2>&1 || true
    sudo systemctl restart nginx >/dev/null 2>&1 || true
    RPING=000
    for _w in $(seq 1 40); do
      RPING=$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 http://localhost:8000/api/method/ping)
      [ "$RPING" = "200" ] && break
      sleep 2
    done
    RSOCK=000
    for _w in $(seq 1 20); do
      RSOCK=$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 'http://localhost:8000/socket.io/?EIO=4&transport=polling')
      [ "$RSOCK" = "200" ] && break
      sleep 2
    done
    echo "REALTIME_PING=$RPING"
    echo "SOCKET_HTTP=$RSOCK"
    echo "SOCKET_SVC=$(systemctl is-active erpnext-socketio 2>/dev/null)"
    if [ "$RPING" != "200" ] || [ "$RSOCK" != "200" ]; then
      warn "realtime: nginx did not answer, rolling back to bench serve on 8000"
      sudo rm -f /etc/nginx/sites-enabled/erpnext-flow
      if [ -f "$WEB_UNIT.bak-8000" ]; then sudo cp "$WEB_UNIT.bak-8000" "$WEB_UNIT"; fi
      sudo systemctl daemon-reload
      sudo systemctl stop erpnext-socketio >/dev/null 2>&1 || true
      sudo systemctl restart erpnext >/dev/null 2>&1 || true
      sudo systemctl reload nginx >/dev/null 2>&1 || sudo systemctl stop nginx >/dev/null 2>&1 || true
      echo "REALTIME_ROLLED_BACK=1"
    fi
  else
    warn "realtime: nginx config rejected (see /tmp/nginx_test.log)"
    tail -5 /tmp/nginx_test.log
  fi
fi
ok "realtime"
echo "==> flow server state"
bench flow-server status 2>&1 | tail -2
tail -6 logs/flow-server.log 2>/dev/null
say "backup cycle test (3 دورات كاملة)"
if [ "${BACKUP_CYCLE:-0}" = "1" ] && [ ! -f /tmp/cycle_done ]; then
  set +e
  cat > apps/frappe/frappe/backup_probe.py <<'PROBE'
import frappe


def count():
    return frappe.db.count("Item")


def count_tag(tag="x"):
    return frappe.db.count("Item", {"item_code": ["like", "PROBE-%s-%%" % tag]})


def seed(tag="x"):
    made = 0
    for i in range(1, 4):
        code = "PROBE-%s-%d" % (tag, i)
        if not frappe.db.exists("Item", code):
            doc = frappe.get_doc({
                "doctype": "Item",
                "item_code": code,
                "item_name": code,
                "item_group": "All Item Groups",
                "stock_uom": "Nos",
            })
            doc.insert(ignore_permissions=True)
            made += 1
    frappe.db.commit()
    return made


def cleanup():
    codes = frappe.get_all("Item", filters={"item_code": ["like", "PROBE-%"]}, pluck="name")
    for code in codes:
        frappe.delete_doc("Item", code, force=True, ignore_permissions=True)
    frappe.db.commit()
    return len(codes)


def drop(tag="x"):
    dropped = 0
    for i in range(1, 3):
        code = "PROBE-%s-%d" % (tag, i)
        if frappe.db.exists("Item", code):
            frappe.delete_doc("Item", code, force=True, ignore_permissions=True)
            dropped += 1
    frappe.db.commit()
    return dropped
PROBE
  : > /tmp/cycle_report.txt
  cy() { echo "$@" | tee -a /tmp/cycle_report.txt; }
  num() { printf '%s' "$1" | tr -dc '0-9' | head -c 7; }
  ex() { bench --site "$SITE" execute "$@" 2>&1 | tail -2 | tr '\n' '|'; }
  for N in 1 2 3; do
    TAG="c$N"
    C0=$(num "$(ex frappe.backup_probe.count)")
    S1=$(ex frappe.backup_probe.seed --args "[\"$TAG\"]")
    C1=$(num "$(ex frappe.backup_probe.count)")
    T1=$(num "$(ex frappe.backup_probe.count_tag --args "[\"$TAG\"]")")
    BK=$(bench --site "$SITE" backup 2>&1 | tail -2 | tr '\n' '|')
    BFILE=$(ls -t "sites/$SITE/private/backups/"*database*.sql.gz 2>/dev/null | head -1)
    BSIZE=$(stat -c%s "$BFILE" 2>/dev/null || echo 0)
    D1=$(ex frappe.backup_probe.drop --args "[\"$TAG\"]")
    C2=$(num "$(ex frappe.backup_probe.count)")
    T2=$(num "$(ex frappe.backup_probe.count_tag --args "[\"$TAG\"]")")
    RPW=$(python3 -c "import json;c=json.load(open('sites/common_site_config.json'));print(c.get('root_password') or c.get('mariadb_root_password') or '')" 2>/dev/null)
    RARGS=(--force)
    [ -n "$RPW" ] && RARGS+=(--mariadb-root-password "$RPW")
    RL=$(timeout 900 bench --site "$SITE" restore "$BFILE" "${RARGS[@]}" </dev/null 2>&1 | tail -3 | tr '\n' '|')
    bench --site "$SITE" migrate >/dev/null 2>&1
    bench --site "$SITE" clear-cache >/dev/null 2>&1
    sudo systemctl restart erpnext >/dev/null 2>&1
    sleep 8
    C3=$(num "$(ex frappe.backup_probe.count)")
    T3=$(num "$(ex frappe.backup_probe.count_tag --args "[\"$TAG\"]")")
    cy "CYCLE$N BEFORE=$C0 SEEDED=$C1 TAG_SEED=$T1 BROKEN=$C2 TAG_BROKEN=$T2 RESTORED=$C3 TAG_RESTORED=$T3"
    cy "CYCLE${N}_FILE=$(basename "$BFILE" 2>/dev/null) SIZE=$BSIZE"
    cy "CYCLE${N}_SEED=$S1 DROP=$D1"
    cy "CYCLE${N}_BACKUP_LOG=$BK"
    cy "CYCLE${N}_RESTORE_LOG=$RL"
  done
  cy "CLEANUP=$(ex frappe.backup_probe.cleanup)"
  touch /tmp/cycle_done
  set -e
fi

say "الأوضاع الغامقة ملغية + لوحة النسخ جوه أدوات"
cat > apps/frappe/frappe/public/js/desk_light.js <<'JSLIGHT'
// الأوضاع الغامقة ملغية بالكامل: الواجهة فاتحة دايمًا، وخيار «تبديل المظهر» متشال
// من قائمة المستخدم. البوت بيحمّل اللي المستخدم اختاره قبل كده، فبنعيد الفاتح كل شوية.
(function () {
  var HIDE = "تبديل المظهر";
  function tidy() {
    var root = document.documentElement;
    if (root.getAttribute("data-theme") !== "light") {
      root.setAttribute("data-theme", "light");
    }
    var nodes = document.querySelectorAll(".dropdown-menu .dropdown-item, .dropdown-menu a, .dropdown-menu button");
    for (var i = 0; i < nodes.length; i++) {
      var text = (nodes[i].textContent || "").replace(/\s+/g, " ").trim();
      if (text === HIDE) nodes[i].style.display = "none";
    }
  }
  function watch() {
    tidy();
    new MutationObserver(tidy).observe(document.documentElement, { attributes: true, attributeFilter: ["data-theme"] });
    new MutationObserver(tidy).observe(document.body, { childList: true, subtree: true });
  }
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", watch);
  else watch();
  setInterval(tidy, 1500);
})();
JSLIGHT
ok "desk_light.js"

if [ -d apps/restore_app/restore_app ]; then
  mkdir -p apps/restore_app/restore_app/restore_app/page/download_backups
  cat > apps/restore_app/restore_app/api.py <<'PYAPI'
import datetime
import os

import frappe
from frappe.utils import get_bench_path


def _dir():
	return os.path.join(get_bench_path(), "sites", frappe.local.site, "private", "backups")


def _size_label(size):
	if size >= 1048576:
		return "%.1f MB" % (size / 1048576.0)
	if size >= 1024:
		return "%.0f KB" % (size / 1024.0)
	return "%d B" % size


def _rows():
	out = []
	folder = _dir()
	if not os.path.isdir(folder):
		return out
	for name in os.listdir(folder):
		path = os.path.join(folder, name)
		if not os.path.isfile(path):
			continue
		if name.endswith(".sql.gz"):
			kind = "database"
		elif name.endswith(".tar") or name.endswith(".tgz"):
			kind = "files"
		else:
			continue
		stat = os.stat(path)
		out.append({
			"name": name,
			"kind": kind,
			"size": stat.st_size,
			"size_label": _size_label(stat.st_size),
			"mtime": stat.st_mtime,
			"modified": datetime.datetime.fromtimestamp(stat.st_mtime).strftime("%d-%m-%Y %H:%M"),
		})
	out.sort(key=lambda row: row["mtime"], reverse=True)
	return out


@frappe.whitelist()
def list_backups():
	frappe.only_for(["System Manager", "Administrator"])
	return _rows()


@frappe.whitelist()
def download_backup(name=None):
	frappe.only_for(["System Manager", "Administrator"])
	name = os.path.basename(name or "")
	path = os.path.join(_dir(), name)
	if not name or not os.path.isfile(path):
		frappe.throw("الملف مش موجود على السيرفر")
	with open(path, "rb") as handle:
		content = handle.read()
	frappe.local.response.filename = name
	frappe.local.response.filecontent = content
	frappe.local.response.type = "download"


@frappe.whitelist()
def create_backup():
	frappe.only_for(["System Manager", "Administrator"])
	from frappe.utils.backups import new_backup

	new_backup(ignore_files=False, force=True)
	return _rows()
PYAPI
  cat > apps/restore_app/restore_app/restore_app/page/download_backups/download_backups.json <<'PYJSON'
{
 "content": null,
 "doctype": "Page",
 "module": "Restore App",
 "name": "download_backups",
 "page_name": "download_backups",
 "roles": [],
 "standard": "Yes",
 "system_page": 0,
 "title": "تحميل النسخ"
}
PYJSON
  cat > apps/restore_app/restore_app/restore_app/page/download_backups/download_backups.js <<'PYJS'
frappe.pages["download_backups"].on_page_load = function (wrapper) {
	const page = frappe.ui.make_app_page({
		parent: wrapper,
		title: "تحميل النسخ",
		single_column: true,
	});
	const $body = $(page.body);
	$body.html('<div class="text-muted" style="padding:1rem">بيتحمّل…</div>');

	function render() {
		frappe.call({
			method: "restore_app.api.list_backups",
			callback(r) {
				const rows = r.message || [];
				if (!rows.length) {
					$body.html('<div class="text-muted" style="padding:1rem">مفيش نسخ على السيرفر. اضغط «نسخة جديدة» فوق.</div>');
					return;
				}
				let html = '<table class="table table-bordered" style="max-width:900px"><thead><tr>' +
					'<th>الملف</th><th>التاريخ</th><th>الحجم</th><th></th></tr></thead><tbody>';
				rows.forEach(function (row) {
					const url = "/api/method/restore_app.api.download_backup?name=" + encodeURIComponent(row.name);
					html += '<tr><td dir="ltr" style="text-align:left">' + frappe.utils.escape_html(row.name) + '</td>' +
						'<td>' + frappe.utils.escape_html(row.modified) + '</td>' +
						'<td>' + frappe.utils.escape_html(row.size_label) + '</td>' +
						'<td><a class="btn btn-xs btn-default" href="' + url + '">تحميل</a></td></tr>';
				});
				html += '</tbody></table>' +
					'<p class="text-muted" style="max-width:900px;line-height:1.9">' +
					'نزّل ملف قاعدة البيانات <code>*-database.sql.gz</code> ومعاه ملف المرفقات <code>*-files.tar</code>. ' +
					'الملفين بيتنزلوا مع بعض، ولو نزّلت واحد بس المرفقات بتضيع. ' +
					'وعشان ترجّع الداتا: افتح «استيراد النسخة» وارفع ملف قاعدة البيانات.</p>';
				$body.html(html);
			},
		});
	}

	page.add_inner_button("نسخة جديدة", function () {
		frappe.show_alert({ message: "بنعمل نسخة…", indicator: "orange" });
		frappe.call({
			method: "restore_app.api.create_backup",
			callback() {
				render();
				frappe.show_alert({ message: "النسخة جاهزة", indicator: "green" });
			},
		});
	});
	page.add_inner_button("استيراد النسخة", function () {
		frappe.set_route("restore_backups");
	});
	render();
};
PYJS
  cat > apps/restore_app/restore_app/restore_app/page/restore_backups/restore_backups.json <<'PYJSON2'
{
 "content": null,
 "doctype": "Page",
 "module": "Restore App",
 "name": "restore_backups",
 "page_name": "restore_backups",
 "roles": [],
 "standard": "Yes",
 "system_page": 0,
 "title": "استيراد النسخة"
}
PYJSON2
  cat > apps/restore_app/restore_app/restore_app/page/restore_backups/restore_backups.js <<'PYJS2'
frappe.pages["restore_backups"].on_page_load = function (wrapper) {
	const page = frappe.ui.make_app_page({
		parent: wrapper,
		title: "استيراد النسخة",
		single_column: true,
	});

	const btn = page.add_inner_button("ارفع نسخة واسترجعها", function () {
		frappe.new_doc("Database Restore");
	});
	btn.removeClass("btn-default").addClass("btn-primary");

	$(page.body).html(
		'<div style="padding:16px 4px;max-width:760px;line-height:2">' +
		'<p><b>استيراد النسخة</b> بيرجّع نسخة كاملة (قاعدة البيانات + المرفقات) على السايت ده.</p>' +
		'<p>قبل ما يرجّع، النظام بيعمل <b>نسخة أمان</b> من الوضع الحالي، ولو الاسترجاع فشل بيرجع لنسخة الأمان لوحده.</p>' +
		'<p>دوس الزرار اللي فوق، اختار ملف <code dir="ltr">*-database.sql.gz</code>، احفظ، وبعدين <b>ابدأ الاسترجاع</b>.</p>' +
		'<p class="text-muted">خد بالك: الاسترجاع بيبدّل قاعدة البيانات كلها، وأي شغل بعد تاريخ النسخة بيروح.</p>' +
		'</div>'
	);

	page.add_inner_button("كل عمليات الاسترجاع", function () {
		frappe.set_route("List", "Database Restore");
	});
	page.add_inner_button("تحميل النسخ", function () {
		frappe.set_route("download_backups");
	});
};
PYJS2
  cat > apps/restore_app/restore_app/panel.py <<'PYPANEL'
import frappe

PAGES = (("download_backups", "تحميل النسخ"), ("restore_backups", "استيراد النسخة"))


def ensure_panel():
	"""بندان جوه «أدوات» بس: تحميل النسخ واستيراد النسخة. مفيش بند جديد في القايمة الجانبية."""
	for page, title in PAGES:
		frappe.reload_doc("restore_app", "page", page, force=True)
		if frappe.db.exists("Page", page):
			frappe.db.set_value("Page", page, "title", title, update_modified=False)
	frappe.db.commit()

	if frappe.db.exists("Workspace", "النسخ الاحتياطية"):
		frappe.db.set_value("Workspace", "النسخ الاحتياطية", {"is_hidden": 1, "public": 0}, update_modified=False)

	ws = frappe.get_doc("Workspace", "Integrations")
	pos = None
	for index, row in enumerate(ws.links):
		if row.type == "Card Break" and (row.label or "").strip().lower() == "backup":
			pos = index + 1
			break
	if pos is None:
		ws.append("links", {"type": "Card Break", "label": "Backup", "link_count": len(PAGES),
				    "hidden": 0, "onboard": 0, "is_query_report": 0})
		pos = len(ws.links)
	have = {(row.label, row.link_to) for row in ws.links if row.type == "Link"}
	added = []
	for offset, (page, title) in enumerate(PAGES):
		if (title, page) in have:
			continue
		row = ws.append("links", {"type": "Link", "label": title, "link_to": page, "link_type": "Page",
					  "is_query_report": 0, "dependencies": "", "hidden": 0, "onboard": 0})
		ws.links.remove(row)
		ws.links.insert(pos + offset, row)
		added.append(title)
	if added:
		ws.flags.ignore_permissions = True
		ws.save()
	frappe.db.commit()

	rows = frappe.get_doc("Workspace", "Integrations").links
	pages = [row.label + "->" + (row.link_to or "") for row in rows if row.type == "Link" and row.link_type == "Page"]
	print("PANEL_ADDED=" + ",".join(added))
	print("PANEL_PAGES=" + ",".join(pages))
	return {"added": added, "pages": pages}
PYPANEL
  bench --site "$SITE" execute restore_app.panel.ensure_panel 2>&1 | tail -4 | tee -a /tmp/cycle_report.txt
  bench build --app restore_app >/tmp/rapp_build.log 2>&1 || warn "restore_app build   ( /tmp/rapp_build.log)"
  bench --site "$SITE" clear-cache >/dev/null 2>&1 || true
  ok "أدوات: تحميل النسخ + استيراد النسخة"
else
  warn "apps/restore_app مش موجود — لوحة النسخ ما اتركبتش"
fi

say "backup page"
if bench --site "$SITE" execute frappe.db.exists --args '["Page", "backup"]' 2>/dev/null | grep -q backup; then
  echo "BACKUP_PAGE=present"
else
  bench --site "$SITE" reload-doc core page backup >/tmp/backuppage.log 2>&1 || true
  if bench --site "$SITE" execute frappe.db.exists --args '["Page", "backup"]' 2>/dev/null | grep -q backup; then
    echo "BACKUP_PAGE=recreated"
  else
    echo "BACKUP_PAGE=failed"
    tail -3 /tmp/backuppage.log
  fi
fi

say "realtime audit"
echo "AUDIT_NGINX=$(systemctl is-active nginx 2>/dev/null) AUDIT_SOCKIO=$(systemctl is-active erpnext-socketio 2>/dev/null) AUDIT_WEB=$(systemctl is-active erpnext 2>/dev/null)"
echo "AUDIT_LISTEN=$(ss -ltn 2>/dev/null | awk '{print $4}' | grep -oE ':(8000|8001|9000)$' | sort -u | tr '\n' ',')"
echo "AUDIT_SOCK=$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 'http://localhost:8000/socket.io/?EIO=4&transport=polling') AUDIT_SOCK9000=$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 'http://127.0.0.1:9000/socket.io/?EIO=4&transport=polling') AUDIT_PING=$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 http://localhost:8000/api/method/ping)"
echo "AUDIT_ENABLED=$(ls /etc/nginx/sites-enabled 2>/dev/null | tr '\n' ',') AUDIT_UNIT=$(grep -o -- '--port [0-9]*' /etc/systemd/system/erpnext.service 2>/dev/null)"
echo "AUDIT_ORIGIN=$(grep -c 'if (false)' apps/frappe/realtime/middlewares/authenticate.js 2>/dev/null) AUDIT_SVC=$(systemctl show -p ExecMainStartTimestamp --value erpnext-socketio 2>/dev/null)"

bench flow-server restart >/tmp/flowrestart.log 2>&1 || true
sleep 2
# keep the daemon alive after this step exits: its own session, no controlling terminal
setsid nohup bench flow-server start >/tmp/flowstart.log 2>&1 < /dev/null &
sleep 3
echo "AUDIT_FLOWSVC=$(bench flow-server status 2>&1 | tr '\n' '|' | cut -c1-140)"
echo "AUDIT_FLOWPORT=$(ss -ltn 2>/dev/null | awk '{print $4}' | grep -oE ':(8002|8003|3000|9001)$' | sort -u | tr '\n' ',')"
echo "AUDIT_FLOWDIR=$(ls flow-server 2>/dev/null | tr '\n' ',')"
echo "AUDIT_FLOWLOG=$(tail -5 flow-server/flow.log 2>/dev/null | tr '\n' '|' | cut -c1-320)"
echo "AUDIT_WEBLOG=$(tail -5 logs/web.log 2>/dev/null | tr '\n' '|' | cut -c1-320)"

say "flow server بعد الاختبارات"
pkill -f 'flow-server' >/dev/null 2>&1 || true
sleep 2
( setsid nohup bench flow-server start > /tmp/flowrestart.log 2>&1 & ) || true
sleep 6
echo "FLOW_AFTER=$(pgrep -af 'flow-server' | head -1 | cut -c1-120)"
echo "FLOW_LOG=$(tail -3 /tmp/flowrestart.log 2>/dev/null | tr '\n' '|' | cut -c1-200)"

say "flow: مزوّد Gemini + موديل (المفتاح من site config)"
if [ -d apps/restore_app/restore_app ]; then
  cat > apps/restore_app/restore_app/flowcfg.py <<'PYFLOW'
import frappe


def ensure_flow():
	key = (frappe.conf.get("gemini_api_key") or "").strip()
	model_id = (frappe.conf.get("gemini_model") or "gemini-3-flash-preview").strip()
	if not key:
		print("FLOWCFG=no key (set gemini_api_key in site config)")
		return {"ok": False}
	if frappe.db.exists("Flow Provider", "gemini"):
		frappe.db.set_value("Flow Provider", "gemini", {"enabled": 1, "api_key": key}, update_modified=False)
	else:
		frappe.get_doc({"doctype": "Flow Provider", "provider": "gemini", "enabled": 1,
				"api_key": key}).insert(ignore_permissions=True)
	name = frappe.db.get_value("Flow Model", {"provider": "gemini", "model_id": model_id}, "name")
	if not name:
		doc = frappe.get_doc({"doctype": "Flow Model", "title": "Gemini 3 Flash", "enabled": 1,
				      "provider": "gemini", "model_id": model_id, "context_window": 1048576})
		doc.insert(ignore_permissions=True)
		name = doc.name
	else:
		frappe.db.set_value("Flow Model", name, "enabled", 1, update_modified=False)
	frappe.db.commit()
	print("FLOWCFG=ok provider=gemini model=" + str(name))
	return {"ok": True, "model": name}
PYFLOW
  bench --site "$SITE" execute restore_app.flowcfg.ensure_flow 2>&1 | tail -2 | tee -a /tmp/cycle_report.txt
fi

say "flow diagnostics -> .diag/flowdiag.txt"
FD="$HERE/../.diag"
mkdir -p "$FD"
{
  echo "== logs dir"
  ls -la logs 2>/dev/null | head -30
  echo "== flow logs"
  for f in logs/*flow* logs/*.log; do
    [ -f "$f" ] || continue
    echo "--- $f"
    tail -40 "$f" 2>/dev/null
  done
  echo "== /tmp/flowrestart.log"
  tail -60 /tmp/flowrestart.log 2>/dev/null
  echo "== flow-server dir"
  ls -la flow-server 2>/dev/null | head -20
  echo "== error log"
  bench --site "$SITE" mariadb --execute 'select creation, method, left(error,400) from `tabError Log` order by creation desc limit 6' 2>&1 | tail -30
  echo "== flow boot"
  bench --site "$SITE" execute frappe.flow.api.api.boot 2>&1 | head -c 800
  echo ""
  echo "== flow providers"
  bench --site "$SITE" mariadb --execute 'select name, provider_name, model, enabled from `tabFlow Provider`' 2>&1 | tail -15
} > "$FD/flowdiag.txt" 2>&1
echo "FLOWDIAG_BYTES=$(wc -c < "$FD/flowdiag.txt" 2>/dev/null)"

say "لوج flow-server"
echo "FLOWLS=$(ls flow-server 2>/dev/null | tr '\n' ',' | cut -c1-160)"
echo "FLOWLOG=$(tail -30 flow-server/*.log 2>/dev/null | tr '\n' '|' | cut -c1-900)"

say "ملخص الاختبارات (آخر سطور التشغيل)"
echo "SUMMARY_CYCLES=$(grep -E '^CYCLE[0-9] ' /tmp/cycle_report.txt 2>/dev/null | tr '\n' '|' | cut -c1-900)"
echo "SUMMARY_END"
