#!/usr/bin/env bash
# apply-security.sh — Run this on the VPS after pulling the repo to apply security hardening.
# Usage: sudo bash apply-security.sh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

info()    { echo -e "${GREEN}[INFO]${NC}  $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $*"; }
error()   { echo -e "${RED}[ERROR]${NC} $*"; exit 1; }

echo ""
echo "======================================================"
echo "   Formboost VPS Security Hardening — Apply Script"
echo "======================================================"
echo ""

# ── Pre-flight checks ─────────────────────────────────────
info "Running pre-flight checks..."

if [ "$EUID" -ne 0 ]; then
  error "Please run as root or with sudo: sudo bash apply-security.sh"
fi

if ! command -v docker >/dev/null 2>&1; then
  error "Docker not found. Is Docker installed?"
fi

if ! docker info >/dev/null 2>&1; then
  error "Docker daemon is not running. Start it with: systemctl start docker"
fi

# Check TRAEFIK_DASHBOARD_USERS is set in server-config/.env
ENV_FILE="$ROOT_DIR/server-config/.env"
if [ ! -f "$ENV_FILE" ]; then
  error "server-config/.env not found. Copy server-config/.env.example and fill in values."
fi

DASHBOARD_USERS="$(grep -E '^TRAEFIK_DASHBOARD_USERS=' "$ENV_FILE" | cut -d= -f2- | tr -d '[:space:]')"
if [ -z "$DASHBOARD_USERS" ]; then
  echo ""
  warn "TRAEFIK_DASHBOARD_USERS is not set in server-config/.env"
  echo ""
  echo "  Generate a bcrypt hash with:"
  echo "    sudo apt-get install -y apache2-utils"
  echo "    htpasswd -nbB admin 'your-secure-password'"
  echo ""
  echo "  Then add to server-config/.env:"
  echo "    TRAEFIK_DASHBOARD_USERS=admin:\$2y\$05\$..."
  echo ""
  error "Set TRAEFIK_DASHBOARD_USERS before running this script."
fi

ADMIN_USERS="$(grep -E '^TRAEFIK_ADMIN_USERS=' "$ENV_FILE" | cut -d= -f2- | tr -d '[:space:]')"
if [ -z "$ADMIN_USERS" ]; then
  echo ""
  warn "TRAEFIK_ADMIN_USERS is not set in server-config/.env"
  echo ""
  echo "  Generate a bcrypt hash with:"
  echo "    htpasswd -nbB admin 'your-admin-password'"
  echo ""
  echo "  Then add to server-config/.env:"
  echo "    TRAEFIK_ADMIN_USERS=admin:\$2y\$05\$..."
  echo ""
  error "Set TRAEFIK_ADMIN_USERS before running this script."
fi

info "Pre-flight checks passed."
echo ""

# ── Ensure Docker networks exist ───────────────────────────
info "Ensuring Docker networks exist..."
docker network inspect server-net >/dev/null 2>&1 || docker network create server-net
docker network inspect backend-net >/dev/null 2>&1 || docker network create backend-net
info "Networks ready."
echo ""

# ── Step 1: server-config (Traefik, Portainer, NewRelic) ──
info "[1/5] Redeploying server-config stack (Traefik, Portainer, New Relic)..."
info "      Traefik will restart — ~2s gap on the proxy, backends stay up."
cd "$ROOT_DIR/server-config"
docker compose up -d --remove-orphans
info "[1/5] Done."
echo ""

# ── Step 2: MySQL ──────────────────────────────────────────
info "[2/6] Redeploying MySQL (moving to backend-net)..."
cd "$ROOT_DIR/services/mysql"
docker compose up -d --remove-orphans
info "[2/6] Done."
echo ""

# ── Step 3: RabbitMQ ───────────────────────────────────────
info "[3/6] Redeploying RabbitMQ (moving to backend-net)..."
cd "$ROOT_DIR/services/rabbitmq"
docker compose up -d --remove-orphans
info "[3/6] Done."
echo ""

# ── Step 4: Prod app stack ─────────────────────────────────
info "[4/6] Redeploying prod app stack..."
cd "$ROOT_DIR/apps/formboost/prod"
docker compose up -d --remove-orphans
info "[4/6] Done."
echo ""

# ── Step 5: n8n ────────────────────────────────────────────
info "[5/6] Redeploying n8n..."
cd "$ROOT_DIR/apps/formboost/n8n"
docker compose up -d --remove-orphans
info "[5/6] Done."
echo ""

# ── Step 6: Dev app stack ──────────────────────────────────
info "[6/6] Redeploying dev app stack..."
cd "$ROOT_DIR/apps/formboost/dev"
docker compose up -d --remove-orphans
info "[6/6] Done."
echo ""

# ── Status summary ─────────────────────────────────────────
echo "======================================================"
echo "   Security Hardening Applied Successfully"
echo "======================================================"
echo ""
info "Container status:"
docker ps --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}' | grep -v "^NAMES" | sort
echo ""
echo "Post-deploy checklist:"
echo "  ✓ MySQL port 3306 no longer exposed publicly"
echo "  ✓ Portainer accessible only via SSH tunnel:"
echo "      ssh -L 9000:localhost:9000 user@$(hostname -I | awk '{print $1}')"
echo "      Then open: http://localhost:9000"
echo "  ✓ Traefik dashboard protected with BasicAuth:"
echo "      ssh -L 8080:localhost:8080 user@$(hostname -I | awk '{print $1}')"
echo "      Then open: http://localhost:8080/dashboard/"
echo "  ✓ HTTP traffic auto-redirects to HTTPS"
echo "  ✓ Security headers applied to all services (prod + dev)"
echo "  ✓ Rate limiting active on core-backend API (100 req/s)"
echo "  ✓ Dev ports 4001 (app-dashboard) and 4002 (admin-dashboard) publicly accessible"
echo ""
echo "To verify security headers:"
echo "  curl -sI https://formboost.app | grep -iE 'strict-transport|x-frame|x-content'"
echo ""
