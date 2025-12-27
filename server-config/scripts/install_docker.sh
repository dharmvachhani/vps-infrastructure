#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

# Installs Docker and Docker Compose plugin. Idempotent.

echo "[install_docker] Checking for Docker..."
if command -v docker >/dev/null 2>&1; then
  echo "[install_docker] Docker already installed: $(docker --version)"
else
  echo "[install_docker] Installing Docker using convenience script"
  apt-get update -y
  apt-get install -y ca-certificates curl gnupg lsb-release
  if curl -fsSL https://get.docker.com -o /tmp/get-docker.sh; then
    sh /tmp/get-docker.sh
  else
    echo "[install_docker] Failed to download Docker installer; attempting apt package"
    apt-get install -y docker.io
  fi
fi

echo "[install_docker] Ensuring docker service is enabled and running"
systemctl enable docker || true
systemctl start docker || true

# Wait for Docker daemon to respond (idempotent).
echo "[install_docker] Waiting for Docker to become available"
for i in {1..30}; do
  if docker info >/dev/null 2>&1; then
    echo "[install_docker] Docker is available"
    break
  fi
  echo "[install_docker] Docker not ready yet (attempt $i/30), sleeping..."
  sleep 1
done
if ! docker info >/dev/null 2>&1; then
  echo "[install_docker] WARNING: Docker did not become available after waiting. You may need to check 'systemctl status docker' or the daemon logs."
fi

echo "[install_docker] Installing Docker Compose plugin if missing"
if docker compose version >/dev/null 2>&1; then
  echo "[install_docker] docker compose available"
else
  apt-get update -y
  apt-get install -y docker-compose-plugin || true
  if ! docker compose version >/dev/null 2>&1; then
    echo "[install_docker] Installing docker-compose binary fallback"
    COMPOSE_BIN=/usr/local/bin/docker-compose
    curl -L "https://github.com/docker/compose/releases/download/v2.20.2/docker-compose-$(uname -s)-$(uname -m)" -o "$COMPOSE_BIN"
    chmod +x "$COMPOSE_BIN"
  fi
fi

echo "[install_docker] Adding current user to 'docker' group (no-op for root)"
if id -nG "${SUDO_USER:-root}" | grep -qw docker; then
  echo "[install_docker] User already in docker group"
else
  usermod -aG docker "${SUDO_USER:-root}" || true
fi

echo "[install_docker] Done"
