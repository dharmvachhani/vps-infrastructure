#!/usr/bin/env bash
# Shared helpers for per-service backup scripts. Source this file; do not run it.
#
# Configurable via environment (or the service's .env):
#   BACKUP_ROOT     base dir for backups        (default: /opt/backups)
#   RETENTION       number of backups to keep   (default: 7)
#   OFFSITE_TARGET  rsync/scp destination        (default: empty = disabled)
#                   e.g. user@host:/backups  or  /mnt/nas/backups

BACKUP_ROOT="${BACKUP_ROOT:-/opt/backups}"
RETENTION="${RETENTION:-7}"
OFFSITE_TARGET="${OFFSITE_TARGET:-}"

bk_stamp() { date +"%Y%m%d_%H%M%S"; }

bk_dir() {
  local svc="$1"
  local d="$BACKUP_ROOT/$svc"
  mkdir -p "$d"
  echo "$d"
}

bk_require_container() {
  local name="$1"
  if ! docker ps --format '{{.Names}}' | grep -qx "$name"; then
    echo "[backup] ERROR: container '$name' is not running" >&2
    exit 1
  fi
}

# bk_finalize <svc> <dir> <file>
# Verifies the artifact is non-empty, prunes to RETENTION newest, offsite-syncs.
bk_finalize() {
  local svc="$1" dir="$2" file="$3"

  if [ ! -s "$file" ]; then
    echo "[backup:$svc] ERROR: backup file is empty, removing: $file" >&2
    rm -f "$file"
    exit 1
  fi
  echo "[backup:$svc] OK $(du -h "$file" | cut -f1) -> $file"

  echo "[backup:$svc] Pruning to newest $RETENTION"
  # shellcheck disable=SC2012
  ls -1t "$dir"/${svc}_*.* 2>/dev/null | tail -n +"$((RETENTION + 1))" | xargs -r rm --

  if [ -n "$OFFSITE_TARGET" ]; then
    echo "[backup:$svc] Offsite sync -> $OFFSITE_TARGET"
    rsync -a --delete "$dir/" "$OFFSITE_TARGET/$svc/"
  fi
}
