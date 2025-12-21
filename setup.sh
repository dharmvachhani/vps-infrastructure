#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"

# Main orchestrator script
# Run as root (or sudo) on a fresh VPS.

if [ "$EUID" -ne 0 ]; then
  echo "Please run as root or with sudo: sudo ./setup.sh"
  exit 1
fi

echo "== VPS Setup: Starting =="

echo "-> Making scripts executable"
chmod +x "$ROOT_DIR"/scripts/*.sh

echo "-> System update + upgrade"
apt-get update -y && apt-get upgrade -y

echo "-> Set timezone to UTC"
if command -v timedatectl >/dev/null 2>&1; then
  timedatectl set-timezone UTC || echo "timedatectl set-timezone failed"
else
  echo "timedatectl not available; skipping timezone set"
fi

echo "-> Ensuring Traefik required files exist"

# ACME file must exist for Let's Encrypt
ACME_FILE="$ROOT_DIR/configs/acme.json"
touch "$ACME_FILE"
chmod 600 "$ACME_FILE"

# Traefik config must exist
TRAefIK_FILE="$ROOT_DIR/configs/traefik.yml"
if [ ! -f "$TRAefIK_FILE" ]; then
    echo "[ERROR] traefik.yml missing in configs/"
    exit 1
fi

echo "-> Installing Docker and Docker Compose"
"$ROOT_DIR"/scripts/install_docker.sh

# Ensure Docker is up before attempting to run docker compose
echo "-> Verifying Docker daemon availability"
if ! docker info >/dev/null 2>&1; then
  echo "[setup] Docker not responding; attempting to start docker service"
  systemctl start docker || true
  for i in {1..30}; do
    if docker info >/dev/null 2>&1; then
      echo "[setup] Docker daemon is ready"
      break
    fi
    echo "[setup] Waiting for Docker to start (attempt $i/30)"
    sleep 1
  done
fi
if ! docker info >/dev/null 2>&1; then
  echo "[setup] ERROR: Docker is still unavailable. Aborting compose step. Check 'systemctl status docker' and /var/log/syslog for errors."
  exit 1
fi

echo "-> Configuring firewall (UFW)"
"$ROOT_DIR"/scripts/configure_firewall.sh

echo "-> Deploying all services via single docker compose run"
"$ROOT_DIR"/scripts/deploy_stack.sh

echo "== VPS Setup: Completed =="
echo "Traefik dashboard: http://<VPS_IP>:8080"
echo "Portainer: http://<VPS_IP>:9000"
# Netdata removed from stack

echo "Tip: Traefik runs without a server-level ACME resolver. Configure TLS per-application via Docker labels or add an ACME resolver to configs/traefik.yml before running if desired."
