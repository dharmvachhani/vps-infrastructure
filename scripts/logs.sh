#!/usr/bin/env bash
set -euo pipefail

# Infra containers have no env prefix (mysql, rabbitmq, traefik, etc.)
INFRA_SERVICES="traefik mysql rabbitmq n8n uptime-kuma filebrowser portainer"

usage() {
  cat <<EOF
Usage: $(basename "$0") <service> [env] [--follow|-f] [--tail|-n N] [--help]

Services:
  App:   core-backend, app-dashboard, admin-dashboard, website
  Infra: traefik, mysql, rabbitmq, n8n, uptime-kuma, filebrowser

Environments: prod (default), dev, stage

Examples:
  $(basename "$0") core-backend              # prod, last 100 lines
  $(basename "$0") core-backend dev -f       # dev env, follow mode
  $(basename "$0") mysql -n 50              # mysql, last 50 lines
  $(basename "$0") traefik -f               # follow traefik logs
EOF
  exit 0
}

is_infra() {
  local svc="$1"
  for s in $INFRA_SERVICES; do [[ "$s" == "$svc" ]] && return 0; done
  return 1
}

[[ $# -eq 0 || "${1:-}" == "--help" || "${1:-}" == "-h" ]] && usage

SERVICE="$1"; shift
ENV="prod"
FOLLOW_FLAG=""
TAIL="100"

while [[ $# -gt 0 ]]; do
  case "$1" in
    -f|--follow)  FOLLOW_FLAG="--follow" ;;
    -n|--tail)    TAIL="${2:?'--tail requires a number'}"; shift ;;
    prod|dev|stage) ENV="$1" ;;
    --help|-h)    usage ;;
    *) echo "Unknown option: $1"; usage ;;
  esac
  shift
done

if is_infra "$SERVICE"; then
  CONTAINER="$SERVICE"
else
  CONTAINER="${ENV}-${SERVICE}"
fi

if ! docker inspect "$CONTAINER" >/dev/null 2>&1; then
  echo "Container '$CONTAINER' not found."
  echo
  echo "Running containers:"
  docker ps --format '  {{.Names}}'
  exit 1
fi

echo "=== Logs: $CONTAINER (tail=$TAIL) ==="
# shellcheck disable=SC2086
docker logs $FOLLOW_FLAG --tail "$TAIL" "$CONTAINER"
