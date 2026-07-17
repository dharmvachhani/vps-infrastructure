#!/usr/bin/env bash
set -euo pipefail

# Installs the systemd service + timer that run nightly service backups.
# Run as root on the VPS: sudo ./install-backups.sh

if [ "$EUID" -ne 0 ]; then
  echo "Please run as root or with sudo: sudo ./install-backups.sh" >&2
  exit 1
fi

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
UNIT_SRC="$REPO_ROOT/server-config/systemd"
UNIT_DST="/etc/systemd/system"

echo "[install-backups] Installing units to $UNIT_DST"
# Render the repo path into the service unit; copy the timer verbatim.
sed "s|__REPO_ROOT__|$REPO_ROOT|g" "$UNIT_SRC/vps-backup.service" > "$UNIT_DST/vps-backup.service"
cp "$UNIT_SRC/vps-backup.timer" "$UNIT_DST/vps-backup.timer"

chmod +x "$REPO_ROOT"/services/*/backup.sh "$REPO_ROOT"/services/run-all-backups.sh

echo "[install-backups] Reloading systemd and enabling timer"
systemctl daemon-reload
systemctl enable --now vps-backup.timer

echo "[install-backups] Done. Status:"
systemctl status vps-backup.timer --no-pager || true
echo ""
echo "[install-backups] Run a backup now with:  sudo systemctl start vps-backup.service"
echo "[install-backups] Follow logs with:       journalctl -u vps-backup.service -f"
