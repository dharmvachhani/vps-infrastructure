#!/usr/bin/env bash
set -euo pipefail

# Scaffold a new application stack from apps/_template.
# Usage: new-app.sh <name> <env> <host> [container-port]
#   name  : app/service name, e.g. core-backend
#   env   : environment, e.g. prod | staging | dev
#   host  : public hostname routed by Traefik, e.g. api.example.com
#   port  : container port the app listens on (default 3000)
#
# Example:
#   ./new-app.sh core-backend prod api.example.com 3000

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
PORT="${4:-3000}"

# Validate inputs
[[ "$APP" =~ ^[a-z0-9-]+$ ]] || { echo "[new-app] name must be lowercase alphanumeric/hyphen: $APP" >&2; exit 1; }
[[ "$ENV" =~ ^[a-z0-9-]+$ ]] || { echo "[new-app] env must be lowercase alphanumeric/hyphen: $ENV" >&2; exit 1; }
[[ "$PORT" =~ ^[0-9]+$ ]]    || { echo "[new-app] port must be numeric: $PORT" >&2; exit 1; }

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

# Render compose (drop the template header comment block)
render "$TEMPLATE_DIR/docker-compose.yml" | sed '/^# App template/,/generated .env\.$/d' > "$DEST/docker-compose.yml"
# Render .env.example, and seed a real .env for convenience (gitignored)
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
