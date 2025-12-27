#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
COMPOSE_FILE="$ROOT_DIR/configs/docker-compose.yml"
TEMPLATE="$ROOT_DIR/configs/traefik.yml.template"
GENERATED="$ROOT_DIR/configs/traefik.yml"
ACME_FILE="$ROOT_DIR/configs/acme.json"

echo "[deploy_stack] Rendering Traefik template if present"
if [ -f "$TEMPLATE" ]; then
	# Load optional env file
	if [ -f "$ROOT_DIR/configs/.env" ]; then
		echo "[deploy_stack] Loading configs/.env"
		set -a
		# shellcheck disable=SC1090
		. "$ROOT_DIR/configs/.env"
		set +a
	fi
	# Use envsubst to replace ${LETSENCRYPT_EMAIL} placeholder
	if command -v envsubst >/dev/null 2>&1; then
		envsubst < "$TEMPLATE" > "$GENERATED"
	else
		# fallback: simple variable replacement with sed for LETSENCRYPT_EMAIL
		EMAIL_VAR="${LETSENCRYPT_EMAIL:-}"
		sed "s|\${LETSENCRYPT_EMAIL:-}|$EMAIL_VAR|g" "$TEMPLATE" > "$GENERATED"
	fi
	echo "[deploy_stack] Traefik config generated at $GENERATED"
fi

echo "[deploy_stack] Preparing ACME storage"
if [ ! -f "$ACME_FILE" ]; then
	touch "$ACME_FILE"
fi
chmod 600 "$ACME_FILE" || true

echo "[deploy_stack] Ensuring Docker network 'server-net' exists"
if ! docker network inspect server-net >/dev/null 2>&1; then
	echo "[deploy_stack] Creating network server-net"
	docker network create server-net
else
	echo "[deploy_stack] Network server-net already exists"
fi

echo "[deploy_stack] Bringing up all services defined in $COMPOSE_FILE"
# Docker Compose paths MUST be relative to the compose file
cd "$ROOT_DIR/configs"

echo "[deploy_stack] Bringing up all services"
docker compose up -d --remove-orphans

echo "[deploy_stack] All services started (Traefik, Portainer, etc.)"
