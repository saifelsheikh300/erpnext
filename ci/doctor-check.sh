#!/usr/bin/env bash
# CI: install ERPNext with the published installer, then run doctor.sh and print its report.
set -x
cd "$GITHUB_WORKSPACE" || exit 1
INSTALL_HR=0 bash install-bench-ubuntu.sh 2>&1 | tail -60
echo "INSTALL_DONE rc=$?"
B="$HOME/frappe/frappe-bench"
echo "=== DOCTOR ==="
DOCTOR_STARTUP_WAIT=10 DOCTOR_POLL=5 bash doctor.sh --site site1.local --bench "$B" --no-repair 2>&1 | tee /tmp/doc.txt
echo "=== DOCTOR_TAIL ==="
tail -30 /tmp/doc.txt
{
  echo '## doctor.sh'
  echo '```'
  cat /tmp/doc.txt
  echo '```'
} >> "$GITHUB_STEP_SUMMARY"
