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

echo "[configure_firewall] Enabling UFW (force)"
ufw --force enable

# Close the Docker/UFW bypass: Docker writes its own iptables rules, so a
# published container port can be reachable from the internet even when UFW says
# "deny". ufw-docker adds a DOCKER-USER rule so UFW governs Docker traffic too.
# Idempotent: 'ufw-docker install' is a no-op if the rule block is already present.
echo "[configure_firewall] Installing ufw-docker integration"
UFW_DOCKER_BIN="/usr/local/bin/ufw-docker"
if [ ! -x "$UFW_DOCKER_BIN" ]; then
  if curl -fsSL https://raw.githubusercontent.com/chaifeng/ufw-docker/master/ufw-docker -o "$UFW_DOCKER_BIN"; then
    chmod +x "$UFW_DOCKER_BIN"
  else
    echo "[configure_firewall] WARNING: could not download ufw-docker; skipping (Docker/UFW bypass remains open)"
  fi
fi
if [ -x "$UFW_DOCKER_BIN" ]; then
  "$UFW_DOCKER_BIN" install
  # Reload so the after.rules change takes effect
  ufw reload || true
fi

echo "[configure_firewall] Status:"
ufw status verbose

echo "[configure_firewall] Done"
