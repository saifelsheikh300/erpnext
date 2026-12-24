import gzip
import json
import os
import subprocess

import frappe
from frappe import _
from frappe.model.document import Document
from frappe.utils import now_datetime


class DatabaseRestore(Document):
    def before_insert(self):
        # بعد الاسترجاع سيريال الاسم ممكن يرجع لورا، فبندوّر على أول اسم فاضي
        # بدل ما يقف بـDuplicate entry.
        if not self.name or frappe.db.exists("Database Restore", self.name):
            self.name = _free_name()


def _free_name():
    used = {row[0] for row in frappe.db.sql("select name from `tabDatabase Restore`")}
    n = 1
    while ("DR-%04d" % n) in used:
        n += 1
    return "DR-%04d" % n


@frappe.whitelist()
def enqueue_restore(docname):
    """بيتنادى من زرار «ابدأ الاسترجاع» في الفورم."""
    doc = frappe.get_doc("Database Restore", docname)
    if not frappe.has_permission("Database Restore", "write", doc=doc):
        frappe.throw(_("مش مسموح لك تعمل استرجاع."))
    if doc.status == "جاري":
        frappe.throw(_("فيه استرجاع شغال بالفعل. استنى لما يخلص."))

    # كل محاولة بتبدأ من صفحة نضيفة
    doc.db_set("status", "قيد الانتظار", update_modified=False)
    doc.db_set("log", "", update_modified=False)
    doc.db_set("reason", "", update_modified=False)
    doc.db_set("started_on", None, update_modified=False)
    doc.db_set("finished_on", None, update_modified=False)
    frappe.db.commit()

    # الـenqueue الأول: لو فشل ما ينفعش نسيب السجل «قيد الانتظار» للأبد.
    try:
        frappe.enqueue(
            "restore_app.restore_app.doctype.database_restore.database_restore.run_restore",
            queue="long",
            timeout=7200,
            docname=doc.name,
        )
    except Exception:
        frappe.log_error(frappe.get_traceback(), "Database Restore: enqueue failed")
        msg = "تعذر إرسال الطلب للخلفية — اتأكد إن الـworker شغال"
        doc.db_set("status", "فشل", update_modified=False)
        doc.db_set("reason", msg, update_modified=False)
        frappe.db.commit()
        frappe.throw(_(msg))
    return doc.name


def _next_name(offset=0):
    """أول رقم فاضي بعد أكبر رقم موجود. بعد الاسترجاع سيريال الاسم بيرجع لورا،
    فالاعتماد على السيريال لوحده بيضرب Duplicate entry."""
    try:
        row = frappe.db.sql(
            "select max(cast(substring(name, 4) as unsigned)) from `tabDatabase Restore`"
        )
        biggest = int(row[0][0] or 0) if row else 0
    except Exception:
        biggest = 0
    return "DR-%04d" % (biggest + 1 + offset)


@frappe.whitelist()
def start_restore(database_file, public_files=None, private_files=None):
    """يعمل الطلب ويبدأ الاسترجاع في خطوة واحدة (للسطر أوامر أو أي أداة خارجية)."""
    doc = None
    for offset in range(50):
        doc = frappe.get_doc({
            "doctype": "Database Restore",
            "database_file": database_file,
            "public_files": public_files,
            "private_files": private_files,
        })
        try:
            doc.insert(ignore_permissions=True, set_name=_next_name(offset))
            break
        except frappe.DuplicateEntryError:
            frappe.db.rollback()
            doc = None
    if doc is None:
        frappe.throw(_("مش قادر أعمل طلب استرجاع جديد — فيه تعارض في الاسم، جرّب تاني."))
    frappe.db.commit()
    enqueue_restore(doc.name)
    return doc.name


def _bench(bench_path):
    candidate = os.path.join(bench_path, "env", "bin", "bench")
    return candidate if os.path.exists(candidate) else "bench"


def _root_password(bench_path):
    pw = os.environ.get("MARIADB_ROOT_PASSWORD") or ""
    if pw:
        return pw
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
    site_path = os.path.abspath(frappe.utils.get_site_path())
    for sub in ("private/files", "public/files"):
        candidate = os.path.join(site_path, sub, name)
        if os.path.exists(candidate):
            return candidate
    return None


def _run(args, bench_path, check=True):
    proc = subprocess.run(
        args,
        cwd=bench_path,
        stdin=subprocess.DEVNULL,
        capture_output=True,
        text=True,
        timeout=7000,
    )
    out = (proc.stdout or "") + (proc.stderr or "")
    if check and proc.returncode != 0:
        raise RuntimeError("فشل الأمر: %s\n%s" % (" ".join(args), out))
    return proc.returncode, out


def _gzip_ok(path):
    """بيفك ضغط الملف بالكامل (مش الهيدر بس) عشان نعرف لو مقطوع أو تالف."""
    try:
        with gzip.open(path, "rb") as f:
            while True:
                if not f.read(4 * 1024 * 1024):
                    break
        return True
    except Exception:
        return False


def _sql_head(path, limit=2 * 1024 * 1024):
    """أول جزء من الـSQL بعد فك الضغط، عشان نتأكد إنه dump فعلاً."""
    with gzip.open(path, "rb") as f:
        return f.read(limit).decode("utf-8", "replace")


def _validate_inputs(db_file, pub_file, priv_file):
    """بيرجع سبب الرفض (نص) لو الملف مش صالح، أو None لو كله تمام.
    بيتنادى قبل أي لمس للسايت — مفيش نسخة أمان ولا استرجاع قبل كده."""
    if not _gzip_ok(db_file):
        return "ملف الداتابيز مش gzip سليم (فك الضغط فشل في نص الملف)."
    try:
        head = _sql_head(db_file)
    except Exception as exc:
        return "مش قادر أقرا محتوى ملف الداتابيز: %s" % exc
    low = head.lower()
    if "create table" not in low and "insert into" not in low:
        return "محتوى الملف مش SQL dump (مفيش CREATE TABLE ولا INSERT INTO)."
    if "tabdoctype" not in low and "tabitem" not in low and "tabsingles" not in low:
        return "الملف مش نسخة ERPNext (مفيش أي جدول من جداول ERPNext زي tabItem أو tabDocType)."
    for label, path in (("ملف المرفقات العامة", pub_file), ("ملف المرفقات الخاصة", priv_file)):
        if not path:
            continue
        code, out = _run(["tar", "-tzf", path], os.path.dirname(path) or ".", check=False)
        if code != 0:
            code, out = _run(["tar", "-tf", path], os.path.dirname(path) or ".", check=False)
        if code != 0:
            msg = " ".join((out or "").split())[:300]
            return "%s مش tarball سليم: %s" % (label, msg or "tar رجع خطأ")
    return None


def _backup_tars(safety_db):
    """ملفات المرفقات اللي اتعملت مع نفس نسخة الأمان (نفس الطابع الزمني)."""
    if not safety_db:
        return (None, None)
    folder = os.path.dirname(safety_db)
    base = os.path.basename(safety_db)
    prefix = base[: -len("-database.sql.gz")] if base.endswith("-database.sql.gz") else base
    pub = os.path.join(folder, prefix + "-files.tar")
    priv = os.path.join(folder, prefix + "-private-files.tar")
    return (pub if os.path.exists(pub) else None, priv if os.path.exists(priv) else None)


def _last_backup_file(bench_path, site):
    folder = os.path.join(bench_path, "sites", site, "private", "backups")
    if not os.path.isdir(folder):
        return None
    files = [os.path.join(folder, f) for f in os.listdir(folder) if f.endswith("-database.sql.gz")]
    if not files:
        return None
    files.sort(key=os.path.getmtime)
    return files[-1]


def _reconnect():
    """بعد الاسترجاع الاتصال القديم بيموت، فبنفتح واحد جديد."""
    try:
        frappe.db.close()
    except Exception:
        pass
    try:
        frappe.db.connect()
        return True
    except Exception:
        return False


NO_ROOT_PASSWORD_MSG = (
    "مفيش root_password في common_site_config.json — الاسترجاع محتاج باسورد الداتابيز"
)


class RootPasswordMissing(Exception):
    """الاسترجاع محتاج باسورد root ومش موجود في الإعدادات."""


def _looks_like_password_prompt(out):
    text = (out or "").lower()
    return "root password" in text or "password:" in text


def _restore(bench, bench_path, base_args, root_pw):
    """بيجرّب تمرير باسورد root، ولو مش موجود بيجرّب من غير باسورد (unix_socket).

    لو bench وقف يسأل على الباسورد، بنرمي استثناء برسالة واضحة بدل ما نسيب
    العملية تعلّق أو تفشل بسبب غامض.
    """
    if not root_pw:
        code, out = _run([bench] + base_args, bench_path, check=False)
        if code != 0 and _looks_like_password_prompt(out):
            raise RootPasswordMissing(NO_ROOT_PASSWORD_MSG)
        return code, out
    code, out = _run(
        [bench] + base_args + ["--mariadb-root-password", root_pw], bench_path, check=False
    )
    if code != 0 and "No such option" in out:
        code, out = _run(
            [bench] + base_args + ["--root-password", root_pw], bench_path, check=False
        )
    return code, out


def _persist(doc):
    """بيكتب الحالة في الداتابيز. بعد الاسترجاع الصف ممكن يكون اختفى (النسخة أقدم
    من الطلب)، فبنكتبه من جديد بنفس الاسم بدل ما نرمي خطأ."""
    values = {
        "log": doc.log,
        "status": doc.status,
        "reason": getattr(doc, "reason", None) or "",
        "started_on": doc.started_on,
        "finished_on": doc.finished_on,
    }
    try:
        if frappe.db.exists("Database Restore", doc.name):
            frappe.db.set_value("Database Restore", doc.name, values, update_modified=False)
        else:
            fresh = frappe.get_doc({
                "doctype": "Database Restore",
                "database_file": doc.database_file,
                "public_files": doc.public_files,
                "private_files": doc.private_files,
                "status": doc.status,
                "reason": getattr(doc, "reason", None) or "",
                "started_on": doc.started_on,
                "finished_on": doc.finished_on,
                "log": doc.log,
            })
            fresh.insert(ignore_permissions=True, set_name=doc.name)
        frappe.db.commit()
    except Exception:
        frappe.log_error(frappe.get_traceback(), "Database Restore: مش قادر أكتب الحالة")


def run_restore(docname):
    doc = frappe.get_doc("Database Restore", docname)
    if doc.status in ("نجح", "فشل", "الملف غير صالح"):
        return
    if doc.status not in ("قيد الانتظار", "جاري"):
        # سجل قديم اتنادى عليه بالغلط: ما نعملش استرجاع من غير طلب واضح
        return

    bench_path = frappe.utils.get_bench_path()
    site = frappe.local.site
    bench = _bench(bench_path)
    root_pw = _root_password(bench_path)
    log = []

    def add(text):
        text = text or ""
        if len(text) > 4000:
            text = text[:2000] + "\n...[مختصر]...\n" + text[-1500:]
        log.append(text)

    def save(status=None, reason=None):
        doc.log = "\n".join(log)[-60000:]
        if status:
            doc.status = status
        if reason is not None:
            doc.reason = reason[:500]
        elif status == "نجح":
            # المحاولة اللي عدّت ما ينفعش تفضل شايلة سبب فشل قديم
            doc.reason = ""
        if status in ("نجح", "فشل", "الملف غير صالح"):
            doc.finished_on = now_datetime()
        _persist(doc)

    doc.db_set("status", "جاري", update_modified=False)
    # كل محاولة بتبدأ من صفحة نضيفة: سبب فشل قديم ما يفضلش معلّق
    doc.db_set("reason", "", update_modified=False)
    doc.reason = ""
    doc.db_set("started_on", now_datetime(), update_modified=False)
    frappe.db.commit()

    db_file = _file_path(doc.database_file)
    pub_file = _file_path(doc.public_files)
    priv_file = _file_path(doc.private_files)

    if not db_file:
        log.append("مش لاقي ملف الداتابيز على السيرفر: %s" % doc.database_file)
        save("فشل", reason="مش لاقي ملف الداتابيز على السيرفر.")
        return

    reason = _validate_inputs(db_file, pub_file, priv_file)
    if reason:
        log.append("الملف غير صالح: " + reason)
        log.append("الموقع ما اتلمسش خالص، ومتعملتش ولا نسخة أمان.")
        save("الملف غير صالح", reason=reason)
        return
    log.append("فحص الملفات: سليم.")

    try:
        log.append("== نسخة أمان من الوضع الحالي ==")
        code, out = _run([bench, "--site", site, "backup", "--with-files"], bench_path, check=False)
        add(out)
        safety = _last_backup_file(bench_path, site)
        log.append("نسخة الأمان: %s" % (safety or "غير معروفة"))

        log.append("\n== الاسترجاع ==")
        args = ["--site", site, "restore", db_file, "--force"]
        if pub_file:
            args += ["--with-public-files", pub_file]
        if priv_file:
            args += ["--with-private-files", priv_file]
        log.append("$ " + " ".join([bench] + args))
        if not root_pw:
            log.append("تنبيه: " + NO_ROOT_PASSWORD_MSG + " — بجرّب من غير باسورد.")
        try:
            code, out = _restore(bench, bench_path, args, root_pw)
        except RootPasswordMissing:
            add(NO_ROOT_PASSWORD_MSG)
            save("فشل", reason=NO_ROOT_PASSWORD_MSG)
            return
        add(out)
        _reconnect()

        if code != 0:
            log.append("\nالاسترجاع فشل (كود %s)." % code)
            if safety:
                log.append("\n== رجوع لنسخة الأمان ==")
                back = ["--site", site, "restore", safety, "--force"]
                pub_b, priv_b = _backup_tars(safety)
                if pub_b:
                    back += ["--with-public-files", pub_b]
                if priv_b:
                    back += ["--with-private-files", priv_b]
                log.append("$ " + " ".join([bench] + back))
                code2, out2 = _restore(bench, bench_path, back, root_pw)
                add(out2)
                _reconnect()
                if code2 == 0:
                    log.append("نسخة الأمان اترجعت.")
                else:
                    log.append("رجوع نسخة الأمان فشل (كود %s)." % code2)
            save("فشل", reason="الاسترجاع فشل — شوف الـLog، ورجعت نسخة الأمان.")
            return

        log.append("\n== migrate ==")
        code, out = _run([bench, "--site", site, "migrate"], bench_path, check=False)
        add(out)
        code, out = _run([bench, "--site", site, "clear-cache"], bench_path, check=False)
        add(out)
        log.append("\nخلص بنجاح.")
        save("نجح")
    except Exception:
        add("\nخطأ غير متوقع:\n" + frappe.get_traceback())
        try:
            _reconnect()
            save("فشل", reason="خطأ غير متوقع أثناء الاسترجاع — شوف الـLog.")
        except Exception:
            pass
