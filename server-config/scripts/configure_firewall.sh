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

# Read allowed ports from ufw.conf if present
UFW_CONF="$ROOT_DIR/ufw.conf"
if [ -f "$UFW_CONF" ]; then
  echo "[configure_firewall] Reading allowed ports from $UFW_CONF"
  while read -r line; do
    port="$(echo "$line" | awk '{print $1}' )"
    # skip empty and comment lines
    [[ -z "$port" || "$port" =~ ^# ]] && continue
    echo "[configure_firewall] Allowing port $port"
    ufw allow "$port" comment "vps-setup"
  done < "$UFW_CONF"
fi

# Restrict port 443 to Cloudflare IP ranges only
# Port 80 remains open to all (required for Let's Encrypt HTTP challenge)
CF_CONF="$ROOT_DIR/cloudflare-ips.conf"
if [ -f "$CF_CONF" ]; then
  echo "[configure_firewall] Restricting port 443 to Cloudflare IPs from $CF_CONF"
  while read -r line; do
    ip="$(echo "$line" | awk '{print $1}')"
    # skip empty and comment lines
    [[ -z "$ip" || "$ip" =~ ^# ]] && continue
    echo "[configure_firewall] Allowing 443 from $ip"
    ufw allow from "$ip" to any port 443 proto tcp comment "cloudflare"
  done < "$CF_CONF"
else
  echo "[configure_firewall] WARNING: cloudflare-ips.conf not found — port 443 remains open to all"
  ufw allow 443 comment "vps-setup"
fi

echo "[configure_firewall] Enabling UFW (force)"
ufw --force enable
echo "[configure_firewall] Status:"
ufw status verbose

echo "[configure_firewall] Done"
