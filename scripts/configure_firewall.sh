#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

# Idempotent UFW configuration
echo "[configure_firewall] Installing UFW if missing"
if ! command -v ufw >/dev/null 2>&1; then
  apt-get update -y
  apt-get install -y ufw
fi

# Set defaults
echo "[configure_firewall] Setting UFW defaults"
ufw default deny incoming || true
ufw default allow outgoing || true

# Read allowed ports from configs/ufw.conf if present
UFW_CONF="$ROOT_DIR/configs/ufw.conf"
if [ -f "$UFW_CONF" ]; then
  echo "[configure_firewall] Reading allowed ports from $UFW_CONF"
  while read -r line; do
    port="$(echo "$line" | awk '{print $1}' )"
    # skip empty and comment lines
    [[ -z "$port" || "$port" =~ ^# ]] && continue
    echo "[configure_firewall] Allowing port $port"
    ufw allow "$port" comment "vps-setup"
  done < "$UFW_CONF"
else
  echo "[configure_firewall] No configs/ufw.conf found; applying default rules"
  ufw allow 22 comment "ssh"
  ufw allow 80 comment "http"
  ufw allow 443 comment "https"
  ufw allow 8080 comment "traefik"
  ufw allow 9000 comment "portainer"
    # netdata removed; do not open 19999 by default
fi

echo "[configure_firewall] Enabling UFW (force)"
ufw --force enable
echo "[configure_firewall] Status:"
ufw status verbose

echo "[configure_firewall] Done"
