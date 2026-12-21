import time
from contextlib import contextmanager

from frappe.utils.file_lock import LockTimeoutError, create_lock, delete_lock

@contextmanager
def file_lock(lock_name, timeout=30):
    deadline = time.time() + timeout
    while True:
        try:
            create_lock(lock_name)
            break
        except FileExistsError:
            if time.time() > deadline:
                raise LockTimeoutError("lock timeout: %s" % lock_name)
            time.sleep(0.1)
    try:
        yield
    finally:
        delete_lock(lock_name)
