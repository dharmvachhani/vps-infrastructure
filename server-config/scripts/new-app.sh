#!/usr/bin/env bash
set -euo pipefail

# Scaffold a new application stack from apps/_template.
# Usage: new-app.sh <name> <env> <host> [container-port]
#   name  : app/service name, e.g. web
#   env   : environment, e.g. prod | staging | dev
#   host  : public hostname routed by Traefik, e.g. api.example.com
#   port  : container port the app listens on (default 80)
#
# Example:
#   ./new-app.sh web dev web.example.com 80

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TEMPLATE_DIR="$REPO_ROOT/apps/_template"

usage() {
  grep '^#' "$0" | sed 's/^# \{0,1\}//'
  exit 1
}

[ "$#" -ge 3 ] || usage

APP="$1"
ENV="$2"
HOST="$3"
PORT="${4:-80}"

# Validate inputs
[[ "$APP" =~ ^[a-z0-9-]+$ ]] || { echo "[new-app] name must be lowercase alphanumeric/hyphen: $APP" >&2; exit 1; }
[[ "$ENV" =~ ^[a-z0-9-]+$ ]] || { echo "[new-app] env must be lowercase alphanumeric/hyphen: $ENV" >&2; exit 1; }
[[ "$HOST" =~ ^([a-z0-9]([a-z0-9-]*[a-z0-9])?\.)*[a-z0-9]([a-z0-9-]*[a-z0-9])?$ ]] || {
  echo "[new-app] host must be a lowercase DNS hostname: $HOST" >&2
  exit 1
}
[[ "$PORT" =~ ^[0-9]{1,5}$ ]] || {
  echo "[new-app] port must be a number from 1 to 65535: $PORT" >&2
  exit 1
}
PORT_NUMBER=$((10#$PORT))
(( PORT_NUMBER >= 1 && PORT_NUMBER <= 65535 )) || {
  echo "[new-app] port must be a number from 1 to 65535: $PORT" >&2
  exit 1
}
PORT="$PORT_NUMBER"

[ -d "$TEMPLATE_DIR" ] || { echo "[new-app] template dir missing: $TEMPLATE_DIR" >&2; exit 1; }

DEST="$REPO_ROOT/apps/$APP/$ENV"
if [ -e "$DEST" ]; then
  echo "[new-app] destination already exists: $DEST" >&2
  exit 1
fi

echo "[new-app] Creating $DEST"
mkdir -p "$DEST"

render() {
  sed -e "s|{{APP}}|$APP|g" \
      -e "s|{{ENV}}|$ENV|g" \
      -e "s|{{HOST}}|$HOST|g" \
      -e "s|{{PORT}}|$PORT|g" \
      "$1"
}

# Render the Compose template.
render "$TEMPLATE_DIR/docker-compose.yml" > "$DEST/docker-compose.yml"
# Render .env.example and seed a real .env for convenience (gitignored).
render "$TEMPLATE_DIR/.env.example" > "$DEST/.env.example"
cp "$DEST/.env.example" "$DEST/.env"

echo "[new-app] Scaffolded:"
echo "  $DEST/docker-compose.yml"
echo "  $DEST/.env.example"
echo "  $DEST/.env            (fill in real values; gitignored)"
echo ""
echo "[new-app] Next steps:"
echo "  1. Point DNS for $HOST at this VPS."
echo "  2. Edit $DEST/.env (image tag, app secrets)."
echo "  3. cd $DEST && docker compose up -d"
