#!/usr/bin/env bash
set -uo pipefail

# Runs every service backup.sh in turn. Continues on failure and reports a
# summary + non-zero exit if any backup failed. Invoked by the systemd timer.

SERVICES_DIR="$(cd "$(dirname "$0")" && pwd)"

failed=()
for script in "$SERVICES_DIR"/*/backup.sh; do
  [ -e "$script" ] || continue
  svc="$(basename "$(dirname "$script")")"
  echo "==== backup: $svc ===="
  if bash "$script"; then
    echo "---- $svc OK ----"
  else
    echo "---- $svc FAILED ----" >&2
    failed+=("$svc")
  fi
done

if [ "${#failed[@]}" -gt 0 ]; then
  echo "[run-all-backups] FAILED: ${failed[*]}" >&2
  exit 1
fi
echo "[run-all-backups] All backups completed successfully"
