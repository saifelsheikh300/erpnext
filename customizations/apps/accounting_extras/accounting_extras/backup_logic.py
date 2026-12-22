"""Pure schedule and remote-retention rules for the Drive backup workflow."""

import re
from datetime import datetime, time, timedelta, timezone
from zoneinfo import ZoneInfo

_BACKUP_SUFFIXES = {
	"database": ("database.sql.gz", "database-enc.sql.gz"),
	"public_files": ("files.tar", "files-enc.tar"),
	"private_files": ("private-files.tar", "private-files-enc.tar"),
	"site_config": ("site_config_backup.json", "site_config_backup-enc.json"),
}
_ALL_SUFFIXES = tuple(suffix for variants in _BACKUP_SUFFIXES.values() for suffix in variants)


def _as_time(value):
	if isinstance(value, time):
		return value.replace(tzinfo=None)
	if isinstance(value, timedelta):
		seconds = int(value.total_seconds()) % 86400
		return time(seconds // 3600, (seconds % 3600) // 60, seconds % 60)
	text = str(value).split(".", 1)[0]
	if len(text.split(":", 1)[0]) == 1:
		text = "0" + text
	return time.fromisoformat(text)


def _as_datetime(value, assume_timezone=None):
	if value is None or value == "":
		return None
	if isinstance(value, datetime):
		result = value
	else:
		result = datetime.fromisoformat(str(value).replace(" ", "T", 1))
	if result.tzinfo is None and assume_timezone:
		result = result.replace(tzinfo=ZoneInfo(assume_timezone))
	return result


def backup_is_due(now, backup_time, interval_hours, last_successful_backup, last_success_timezone=None):
	"""Run after configured wall time, comparing the interval as real elapsed time."""
	now = _as_datetime(now)
	last = _as_datetime(last_successful_backup, last_success_timezone)
	if now.timetz().replace(tzinfo=None) < _as_time(backup_time):
		return False
	if last is None:
		return True
	if now.tzinfo is not None or last.tzinfo is not None:
		zone = now.tzinfo or last.tzinfo
		if now.tzinfo is None:
			now = now.replace(tzinfo=zone)
		if last.tzinfo is None:
			last = last.replace(tzinfo=zone)
		elapsed = now.astimezone(timezone.utc) - last.astimezone(timezone.utc)
	else:
		elapsed = now - last
	return elapsed >= timedelta(hours=int(interval_hours))


def old_backup_files(remote_names, site, keep_count):
	"""Return only recognized files from complete, older Bench backup generations."""
	site_slug = site.replace(".", "_")
	escaped_site = re.escape(site_slug)
	pattern = re.compile(rf"^(\d{{8}}_\d{{6}})-{escaped_site}-({'|'.join(re.escape(s) for s in _ALL_SUFFIXES)})$")
	generations = {}
	for name in remote_names:
		match = pattern.fullmatch(name)
		if match:
			generations.setdefault(match.group(1), set()).add(match.group(2))
	complete = [
		prefix
		for prefix, suffixes in generations.items()
		if all(any(suffix in suffixes for suffix in variants) for variants in _BACKUP_SUFFIXES.values())
	]
	complete.sort(reverse=True)
	keep = set(complete[: max(1, int(keep_count))])
	complete_set = set(complete)
	return sorted(
		f"{prefix}-{site_slug}-{suffix}"
		for prefix, suffixes in generations.items()
		if prefix in complete_set and prefix not in keep
		for suffix in suffixes
	)
