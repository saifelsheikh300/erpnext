import json
import os
import re
import subprocess

import frappe
from frappe import _
from frappe.model.document import Document
from frappe.utils import now_datetime


class DatabaseRestore(Document):
    def after_insert(self):
        enqueue_restore(self.name)


def enqueue_restore(docname):
    frappe.enqueue(
        "restore_app.restore_app.doctype.database_restore.database_restore.run_restore",
        queue="long",
        timeout=7200,
        docname=docname,
    )


def _bench_path():
    return frappe.utils.get_bench_path()


def _root_password(bench_path):
    path = os.path.join(bench_path, "sites", "common_site_config.json")
    try:
        with open(path) as f:
            return (json.load(f) or {}).get("root_password") or ""
    except Exception:
        return ""


def _file_path(file_url):
    if not file_url:
        return None
    name = os.path.basename(file_url)
    site_path = frappe.utils.get_site_path()
    for sub in ("private/files", "public/files"):
        candidate = os.path.join(site_path, sub, name)
        if os.path.exists(candidate):
            return candidate
    return None


def _run(args, bench_path, check=True):
    proc = subprocess.run(
        args,
        cwd=bench_path,
        capture_output=True,
        text=True,
        timeout=7000,
    )
    out = (proc.stdout or "") + (proc.stderr or "")
    if check and proc.returncode != 0:
        raise RuntimeError("فشل الأمر: %s\n%s" % (" ".join(args), out))
    return proc.returncode, out


def _last_backup_file(bench_path, site):
    folder = os.path.join(bench_path, "sites", site, "private", "backups")
    if not os.path.isdir(folder):
        return None
    files = [os.path.join(folder, f) for f in os.listdir(folder) if f.endswith("-database.sql.gz")]
    if not files:
        return None
    files.sort(key=os.path.getmtime)
    return files[-1]


def run_restore(docname):
    doc = frappe.get_doc("Database Restore", docname)
    bench_path = _bench_path()
    site = frappe.local.site
    root_pw = _root_password(bench_path)
    log = []

    def save(status=None):
        doc.log = "\n".join(log)[-60000:]
        if status:
            doc.status = status
        if status in ("نجح", "فشل"):
            doc.finished_on = now_datetime()
        doc.flags.ignore_permissions = True
        doc.save(ignore_permissions=True)
        frappe.db.commit()

    doc.db_set("status", "جاري", update_modified=False)
    doc.db_set("started_on", now_datetime(), update_modified=False)
    frappe.db.commit()

    db_file = _file_path(doc.database_file)
    pub_file = _file_path(doc.public_files)
    priv_file = _file_path(doc.private_files)

    if not db_file:
        log.append("مش لاقي ملف الداتابيز على السيرفر: %s" % doc.database_file)
        save("فشل")
        return

    try:
        log.append("== نسخة أمان من الوضع الحالي ==")
        code, out = _run(["bench", "--site", site, "backup", "--with-files"], bench_path)
        log.append(out)
        safety = _last_backup_file(bench_path, site)
        log.append("نسخة الأمان: %s" % (safety or "غير معروفة"))

        log.append("\n== الاسترجاع ==")
        args = ["bench", "--site", site, "restore", db_file, "--force"]
        if pub_file:
            args += ["--with-public-files", pub_file]
        if priv_file:
            args += ["--with-private-files", priv_file]
        if root_pw:
            args += ["--mariadb-root-password", root_pw]
        log.append("$ " + " ".join(args))
        code, out = _run(args, bench_path, check=False)
        log.append(out)

        if code != 0:
            log.append("\nالاسترجاع فشل (كود %s)." % code)
            if safety:
                log.append("\n== رجوع لنسخة الأمان ==")
                back = ["bench", "--site", site, "restore", safety, "--force"]
                if root_pw:
                    back += ["--mariadb-root-password", root_pw]
                log.append("$ " + " ".join(back))
                code2, out2 = _run(back, bench_path, check=False)
                log.append(out2)
                log.append("نسخة الأمان اترجعت." if code2 == 0 else "رجوع نسخة الأمان فشل (كود %s)." % code2)
            save("فشل")
            return

        log.append("\n== migrate ==")
        code, out = _run(["bench", "--site", site, "migrate"], bench_path, check=False)
        log.append(out)
        code, out = _run(["bench", "--site", site, "clear-cache"], bench_path, check=False)
        log.append(out)
        log.append("\nخلص بنجاح.")
        save("نجح")
    except Exception:
        log.append("\nخطأ غير متوقع:\n" + frappe.get_traceback())
        save("فشل")
