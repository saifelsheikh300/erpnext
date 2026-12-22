"""ERPNext Drive backup settings, scheduler, and long-queue runner."""

import json
from datetime import datetime
import os
import subprocess
from pathlib import Path
from zoneinfo import ZoneInfo

import frappe
from frappe.utils import get_system_timezone, now_datetime

from accounting_extras.backup_logic import backup_is_due


DEFAULTS = {
	"enabled": 1,
	"backup_time": "02:30:00",
	"backup_timezone": "Africa/Cairo",
	"interval_hours": 24,
	"backup_count": 7,
	"drive_folder": "ERPNext Backups",
}


def ensure_backup_settings():
	"""Create defaults for a new install without overwriting existing choices."""
	doc = frappe.get_single("Backup Settings")
	changed = False
	for field, default in DEFAULTS.items():
		value = frappe.db.get_single_value("Backup Settings", field)
		if value is None or value == "":
			setattr(doc, field, default)
			changed = True
	if changed or doc.is_new():
		doc.save(ignore_permissions=True)
	return doc


def get_settings():
	"""Print one machine-readable settings record for the installed shell runner."""
	doc = frappe.get_single("Backup Settings")
	data = {field: doc.get(field) for field in (*DEFAULTS, "last_successful_backup")}
	print("ERP_BACKUP_SETTINGS=" + json.dumps(data, default=str, separators=(",", ":")))


def record_success():
	"""Record success only after the shell runner has verified the Drive upload."""
	doc = frappe.get_single("Backup Settings")
	doc.last_successful_backup = now_datetime()
	doc.save(ignore_permissions=True)
	frappe.db.commit()
	print("ERP_BACKUP_SUCCESS=" + str(doc.last_successful_backup))


def check_and_enqueue():
	"""Short cron hook: check settings and enqueue at most one backup job per site."""
	ensure_backup_settings()
	doc = frappe.get_single("Backup Settings")
	if not doc.enabled:
		return
	try:
		backup_timezone = ZoneInfo(doc.backup_timezone or "Africa/Cairo")
		now_in_backup_zone = datetime.now(backup_timezone)
	except (KeyError, ValueError):
		frappe.log_error(f"Invalid backup timezone: {doc.backup_timezone}", "Google Drive backup configuration")
		return
	if not backup_is_due(
		now_in_backup_zone,
		doc.backup_time,
		doc.interval_hours,
		doc.last_successful_backup,
		last_success_timezone=get_system_timezone(),
	):
		return
	config = Path.home() / ".config" / "rclone" / "rclone.conf"
	if not config.is_file():
		return
	try:
		remotes = subprocess.run(["rclone", "listremotes"], check=True, capture_output=True, text=True, timeout=15)
		if "gdrive:" not in remotes.stdout.splitlines():
			return
		# Check access only when a backup is due, so a broken token does not create large local backups.
		subprocess.run(["rclone", "lsd", "gdrive:"], check=True, capture_output=True, text=True, timeout=30)
	except (OSError, subprocess.SubprocessError):
		frappe.logger("accounting_extras.backup").warning(
			"Drive access check failed; scheduled backup skipped until the remote is reachable."
		)
		return
	frappe.enqueue(
		run_backup,
		queue="long",
		timeout=21600,
		job_id="erpnext-drive-backup",
		deduplicate=True,
		enqueue_after_commit=True,
	)


def run_backup():
	"""Long worker wrapper. The shell script owns upload, verification, and retention."""
	site = frappe.local.site
	lock = frappe.cache().lock(f"erpnext-drive-backup:{site}", timeout=21600)
	if not lock.acquire(blocking=False):
		frappe.logger("accounting_extras.backup").info("Backup already running for %s", site)
		return
	try:
		bench_dir = Path(frappe.__file__).resolve().parents[3]
		script = Path.home() / ".local" / "bin" / "erpnext-backup-to-drive"
		if not script.is_file():
			frappe.throw(f"Drive backup runner is missing: {script}")
		env = os.environ.copy()
		env["PATH"] = f"{Path.home() / '.local' / 'bin'}:{env.get('PATH', '')}"
		result = subprocess.run(
			["bash", str(script), site, str(bench_dir)],
			check=True,
			capture_output=True,
			text=True,
			env=env,
			timeout=21600,
		)
		frappe.logger("accounting_extras.backup").info("Backup completed for %s: %s", site, result.stdout[-4000:])
	except Exception:
		frappe.log_error(frappe.get_traceback(), "Google Drive backup failed")
		raise
	finally:
		lock.release()
