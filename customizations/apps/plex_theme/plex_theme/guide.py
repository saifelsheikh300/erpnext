# -*- coding: utf-8 -*-
"""دليل التكامل للمبرمج — صفحة جوه البرنامج.

المصدر الوحيد هو ملف `integration-api.md` اللي في الريبو. وقت التثبيت (أو أي
`bench migrate`) بنقرا أحدث نسخة موجودة على الجهاز، بنخزّنها في ملف خاص بالموقع،
وبعدها الصفحة (`Integration Guide` جوه الديسك) بتتحوّل من الملف ده عند الفتح.

عشان الصفحة تتحدّث بعد أي تعديل في الملف: شغّل
    bench --site <site> migrate
أو
    bench --site <site> execute plex_theme.guide.refresh
"""

import hashlib
import json
import os
import re

import frappe

DOCTYPE = "Integration Guide"
GUIDE_TITLE = "دليل التكامل للمبرمج"
MD_NAME = "integration-api.md"

# صفحة تانية بنفس الفكرة: النسخ الاحتياطي والاسترجاع، مصدرها docs/BACKUP-RESTORE.md
BACKUP_DOCTYPE = "Backup Guide"
BACKUP_TITLE = "النسخ الاحتياطي والاسترجاع"
BACKUP_MD = "BACKUP-RESTORE.md"

# ------------------------------------------------------------------ markdown


def _esc(text):
    return text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


_INLINE_CODE = re.compile(r"`([^`]+)`")
_LINK = re.compile(r"\[([^\]]*)\]\(([^)\s]+)\)")
_BOLD = re.compile(r"\*\*([^*]+)\*\*")
_ITAL = re.compile(r"(?<!\*)\*([^*\n]+)\*(?!\*)")
_LIST_ITEM = re.compile(r"^(\s*)([-*+]|\d+\.)\s+(.*)$")


def _inline(text):
    codes = []

    def stash(m):
        codes.append(m.group(1))
        return "\x00%d\x00" % (len(codes) - 1)

    t = _INLINE_CODE.sub(stash, text)
    t = _esc(t)
    t = _LINK.sub(
        lambda m: '<a href="%s" target="_blank" rel="noopener">%s</a>' % (_esc(m.group(2)), m.group(1)),
        t,
    )
    t = _BOLD.sub(r"<strong>\1</strong>", t)
    t = _ITAL.sub(r"<em>\1</em>", t)
    return re.sub(r"\x00(\d+)\x00", lambda m: "<code>%s</code>" % _esc(codes[int(m.group(1))]), t)


def _cells(row):
    row = row.strip()
    if row.startswith("|"):
        row = row[1:]
    if row.endswith("|"):
        row = row[:-1]
    return [c.strip().replace("\\|", "|") for c in re.split(r"(?<!\\)\|", row)]


def _aligns(sep):
    out = []
    for c in _cells(sep):
        c = c.strip()
        if c.startswith(":") and c.endswith(":"):
            out.append("center")
        elif c.endswith(":"):
            out.append("left")
        elif c.startswith(":"):
            out.append("right")
        else:
            out.append("")
    return out


def _is_sep(line):
    s = line.strip()
    return bool(s) and "|" in s and "-" in s and re.match(r"^\|?[\s:|-]+\|[\s:|-]*$", s)


def _starts_block(line):
    s = line.strip()
    if not s:
        return True
    if s.startswith("```") or s.startswith("|") or s.startswith(">"):
        return True
    if re.match(r"^#{1,6}\s+", s):
        return True
    if re.match(r"^(\-{3,}|\*{3,}|_{3,})$", s):
        return True
    return bool(_LIST_ITEM.match(line))


def _table(header, aligns, rows):
    def cell(tag, value, idx):
        al = aligns[idx] if idx < len(aligns) else ""
        style = ' style="text-align:%s"' % al if al else ""
        return "<%s%s>%s</%s>" % (tag, style, _inline(value), tag)

    out = ['<table><thead><tr>']
    out += [cell("th", h, k) for k, h in enumerate(header)]
    out.append("</tr></thead><tbody>")
    for row in rows:
        row = row + [""] * (len(header) - len(row))
        out.append("<tr>")
        out += [cell("td", c, k) for k, c in enumerate(row[: len(header)])]
        out.append("</tr>")
    out.append("</tbody></table>")
    return "".join(out)


def _list_block(lines, i):
    """قائمة بسيطة بمستويين — كفاية لشكل المستند ده."""
    n = len(lines)
    first = _LIST_ITEM.match(lines[i])
    base = len(first.group(1))
    ordered = first.group(2)[0].isdigit()
    tag = "ol" if ordered else "ul"
    items = []  # [(text, [subitems])]
    while i < n:
        m = _LIST_ITEM.match(lines[i])
        if not m:
            if lines[i].strip() and items:
                items[-1][0] += " " + lines[i].strip()
                i += 1
                continue
            break
        indent = len(m.group(1))
        if indent < base:
            break
        if indent > base:
            sub = _list_block(lines, i)
            if items:
                items[-1][1].append(sub[0])
            i = sub[1]
            continue
        if m.group(2)[0].isdigit() != ordered:
            break
        items.append([m.group(3).strip(), []])
        i += 1
    out = ["<%s>" % tag]
    for text, subs in items:
        out.append("<li>%s%s</li>" % (_inline(text), "".join(subs)))
    out.append("</%s>" % tag)
    return "".join(out), i


def md_to_html(md):
    lines = md.replace("\r\n", "\n").replace("\t", "    ").split("\n")
    n = len(lines)
    out = []
    i = 0
    while i < n:
        line = lines[i]
        s = line.strip()

        if s.startswith("```"):
            lang = s[3:].strip()
            i += 1
            buf = []
            while i < n and not lines[i].strip().startswith("```"):
                buf.append(lines[i])
                i += 1
            i += 1
            cls = ' class="language-%s"' % _esc(lang) if lang else ""
            out.append("<pre><code%s>%s</code></pre>" % (cls, _esc("\n".join(buf))))
            continue

        m = re.match(r"^(#{1,6})\s+(.*)$", s)
        if m:
            lvl = len(m.group(1))
            out.append("<h%d>%s</h%d>" % (lvl, _inline(m.group(2).strip()), lvl))
            i += 1
            continue

        if re.match(r"^(\-{3,}|\*{3,}|_{3,})$", s):
            out.append("<hr>")
            i += 1
            continue

        if s.startswith("|") and i + 1 < n and _is_sep(lines[i + 1]):
            header = _cells(s)
            aligns = _aligns(lines[i + 1])
            i += 2
            rows = []
            while i < n and lines[i].strip().startswith("|"):
                rows.append(_cells(lines[i].strip()))
                i += 1
            out.append(_table(header, aligns, rows))
            continue

        if s.startswith(">"):
            buf = []
            while i < n and lines[i].strip().startswith(">"):
                buf.append(lines[i].strip()[1:].strip())
                i += 1
            out.append("<blockquote>%s</blockquote>" % md_to_html("\n".join(buf)))
            continue

        if _LIST_ITEM.match(line):
            html_list, i = _list_block(lines, i)
            out.append(html_list)
            continue

        if not s:
            i += 1
            continue

        buf = []
        while i < n and lines[i].strip() and not _starts_block(lines[i]):
            buf.append(lines[i].strip())
            i += 1
        if buf:
            out.append("<p>%s</p>" % _inline(" ".join(buf)))
        else:
            i += 1

    return "\n".join(out)


# ------------------------------------------------------------------ styling

CSS = """
.ig-guide{direction:rtl;text-align:right;line-height:1.9;color:#1f272e;max-width:1100px;font-size:14px}
.ig-guide h1{font-size:1.55rem;margin:0 0 1rem;font-weight:700}
.ig-guide h2{font-size:1.25rem;margin:2rem 0 .75rem;padding-bottom:.35rem;border-bottom:1px solid #e2e6e9}
.ig-guide h3{font-size:1.08rem;margin:1.4rem 0 .5rem;color:#2c3e50}
.ig-guide p,.ig-guide li{unicode-bidi:plaintext}
.ig-guide table{border-collapse:collapse;width:100%;margin:1rem 0;font-size:.9rem;unicode-bidi:plaintext}
.ig-guide th,.ig-guide td{border:1px solid #d1d8dd;padding:6px 10px;vertical-align:top}
.ig-guide th{background:#f4f6f8;font-weight:600}
.ig-guide pre{direction:ltr;text-align:left;background:#1f272e;color:#e6edf3;padding:12px 14px;
  border-radius:8px;overflow:auto;unicode-bidi:isolate;margin:1rem 0}
.ig-guide pre code{background:none;color:inherit;padding:0;font-size:.85rem;direction:ltr;unicode-bidi:isolate}
.ig-guide code{background:#f0f2f5;padding:1px 5px;border-radius:4px;font-size:.88em;
  direction:ltr;unicode-bidi:isolate;display:inline-block}
.ig-guide blockquote{margin:1rem 0;padding:.6rem 1rem;border-right:3px solid #2490ef;background:#f6faff;color:#3b4a56}
.ig-guide ul,.ig-guide ol{padding-inline-start:1.5rem;margin:.6rem 0}
.ig-guide li{margin:.25rem 0}
.ig-guide a{color:#2490ef;text-decoration:none}
.ig-guide hr{border:none;border-top:1px solid #e2e6e9;margin:1.5rem 0}
.ig-guide .ig-note{background:#fff8e6;border:1px solid #f5d99b;border-radius:8px;padding:.6rem .9rem;font-size:.9rem}
"""


# ------------------------------------------------------------------ storage


def _site_file(name):
    return frappe.get_site_path("private", name)


def _meta_file():
    return _site_file("integration-guide.meta.json")


def _candidates(repo_dir=None):
    home = os.path.expanduser("~")
    paths = []
    if repo_dir:
        paths.append(os.path.join(repo_dir, "integration-api.md"))
        paths.append(os.path.join(os.path.dirname(os.path.abspath(repo_dir)), "integration-api.md"))
    paths += [
        os.path.join(home, "erpnext", MD_NAME),
        os.path.join(home, "erpnext", "customizations", MD_NAME),
        os.path.join(home, "src", "erpnext-main", MD_NAME),
        os.path.join(home, "src", "erpnext-main", "customizations", MD_NAME),
        os.path.join(frappe.get_app_path("plex_theme"), MD_NAME),
    ]
    return paths


def _read_source(repo_dir=None):
    """أحدث نسخة موجودة من ملف الدليل. بيرجّع (نص, مسار) أو (None, None)."""
    best = (None, None, -1)
    for path in _candidates(repo_dir):
        try:
            if os.path.isfile(path):
                mtime = os.path.getmtime(path)
                if mtime > best[2]:
                    with open(path, encoding="utf-8") as f:
                        text = f.read()
                    if text.strip():
                        best = (text, path, mtime)
        except Exception:
            continue
    return best[0], best[1]


def _ensure_doctype():
    """لو الموقع قديم ومتعملّوش migrate، بننشئ DocType الصفحة من ملفات التطبيق."""
    try:
        if frappe.db.exists("DocType", DOCTYPE):
            return True
        frappe.reload_doc("plex_theme", "doctype", "integration_guide", force=True)
        frappe.db.commit()
        return frappe.db.exists("DocType", DOCTYPE)
    except Exception:
        return False


def refresh(repo_dir=None):
    """يخزّن أحدث نسخة من ملف الدليل للموقع. بيتنادى من التثبيت ومن after_migrate."""
    _ensure_doctype()
    text, path = _read_source(repo_dir)
    if not text:
        return {"ok": False, "error": "مفيش نسخة من %s على الجهاز" % MD_NAME}
    sha = hashlib.sha256(text.encode("utf-8")).hexdigest()
    try:
        with open(_site_file("integration-guide.md"), "w", encoding="utf-8") as f:
            f.write(text)
        with open(_meta_file(), "w", encoding="utf-8") as f:
            json.dump({"source": path, "sha256": sha, "bytes": len(text.encode("utf-8"))}, f, ensure_ascii=False)
    except Exception as e:
        return {"ok": False, "error": str(e)}
    return {"ok": True, "source": path, "sha256": sha, "bytes": len(text.encode("utf-8"))}


def _stored():
    path = _site_file("integration-guide.md")
    if not os.path.isfile(path):
        return None
    try:
        with open(path, encoding="utf-8") as f:
            return f.read()
    except Exception:
        return None


def _meta():
    try:
        with open(_meta_file(), encoding="utf-8") as f:
            return json.load(f)
    except Exception:
        return {}


def render(md=None):
    md = md if md is not None else _stored()
    if not md:
        return (
            '<div class="ig-guide"><div class="ig-note">مفيش نسخة من ملف الدليل على السيرفر. '
            "شغّل: <code>bench --site %s execute plex_theme.guide.refresh</code></div></div>" % frappe.local.site
        )
    meta = _meta()
    head = (
        '<div class="ig-guide"><p class="ig-note">الصفحة دي متولّدة من <code>%s</code>'
        "%s. عشان تحدّثها: <code>bench --site %s migrate</code>.</p>"
        % (
            _esc(meta.get("source") or MD_NAME),
            " — %s بايت" % meta.get("bytes") if meta.get("bytes") else "",
            frappe.local.site,
        )
    )
    return head + md_to_html(md) + "</div>"


@frappe.whitelist()
def get_html():
    """بترجّع صفحة الدليل جاهزة للعرض (بتتنادى من فورم Integration Guide)."""
    md = _stored()
    if md is None:
        refresh()
        md = _stored()
    meta = _meta()
    return {"html": render(md), "source": meta.get("source"), "bytes": meta.get("bytes")}


def ensure_doctype():
    """يتأكد إن الصفحة موجودة في الديسك وليها دور مناسب."""
    if frappe.db.exists("DocType", DOCTYPE):
        return True
    return False


# ------------------------------------------------------------------ النسخ الاحتياطي


def _backup_candidates(repo_dir=None):
    """ملف docs/BACKUP-RESTORE.md — في الريبو تحت docs/، مش جوه customizations/."""
    home = os.path.expanduser("~")
    paths = []
    if repo_dir:
        root = os.path.dirname(os.path.abspath(repo_dir))
        paths.append(os.path.join(root, "docs", BACKUP_MD))
        paths.append(os.path.join(repo_dir, "docs", BACKUP_MD))
    paths += [
        os.path.join(home, "erpnext", "docs", BACKUP_MD),
        os.path.join(home, "src", "erpnext-main", "docs", BACKUP_MD),
        os.path.join(os.path.expanduser("~"), "docs", BACKUP_MD),
    ]
    return paths


def _backup_read(repo_dir=None):
    best = (None, None, -1)
    for path in _backup_candidates(repo_dir):
        try:
            if os.path.isfile(path):
                mtime = os.path.getmtime(path)
                if mtime > best[2]:
                    with open(path, encoding="utf-8") as f:
                        text = f.read()
                    if text.strip():
                        best = (text, path, mtime)
        except Exception:
            continue
    return best[0], best[1]


def _backup_ensure_doctype():
    try:
        if frappe.db.exists("DocType", BACKUP_DOCTYPE):
            return True
        frappe.reload_doc("plex_theme", "doctype", "backup_guide", force=True)
        frappe.db.commit()
        return frappe.db.exists("DocType", BACKUP_DOCTYPE)
    except Exception:
        return False


def refresh_backup(repo_dir=None):
    """يخزّن أحدث نسخة من docs/BACKUP-RESTORE.md للموقع."""
    _backup_ensure_doctype()
    text, path = _backup_read(repo_dir)
    if not text:
        return {"ok": False, "error": "مفيش نسخة من %s على الجهاز" % BACKUP_MD}
    sha = hashlib.sha256(text.encode("utf-8")).hexdigest()
    try:
        with open(_site_file("backup-guide.md"), "w", encoding="utf-8") as f:
            f.write(text)
        with open(_site_file("backup-guide.meta.json"), "w", encoding="utf-8") as f:
            json.dump({"source": path, "sha256": sha, "bytes": len(text.encode("utf-8"))}, f, ensure_ascii=False)
    except Exception as e:
        return {"ok": False, "error": str(e)}
    return {"ok": True, "source": path, "sha256": sha, "bytes": len(text.encode("utf-8"))}


def _backup_stored():
    path = _site_file("backup-guide.md")
    if not os.path.isfile(path):
        return None
    try:
        with open(path, encoding="utf-8") as f:
            return f.read()
    except Exception:
        return None


def _backup_meta():
    try:
        with open(_site_file("backup-guide.meta.json"), encoding="utf-8") as f:
            return json.load(f)
    except Exception:
        return {}


def render_backup(md=None):
    md = md if md is not None else _backup_stored()
    if not md:
        return (
            '<div class="ig-guide"><div class="ig-note">مفيش نسخة من ملف الدليل على السيرفر. '
            "شغّل: <code>bench --site %s execute plex_theme.guide.refresh_backup</code></div></div>" % frappe.local.site
        )
    meta = _backup_meta()
    head = (
        '<div class="ig-guide"><p class="ig-note">الصفحة دي متولّدة من <code>%s</code>'
        "%s. عشان تحدّثها: <code>bench --site %s migrate</code>.</p>"
        % (
            _esc(meta.get("source") or BACKUP_MD),
            " — %s بايت" % meta.get("bytes") if meta.get("bytes") else "",
            frappe.local.site,
        )
    )
    return head + md_to_html(md) + "</div>"


@frappe.whitelist()
def get_backup_html():
    """بترجّع صفحة النسخ الاحتياطي جاهزة للعرض (من فورم Backup Guide)."""
    md = _backup_stored()
    if md is None:
        refresh_backup()
        md = _backup_stored()
    meta = _backup_meta()
    return {"html": render_backup(md), "source": meta.get("source"), "bytes": meta.get("bytes")}
