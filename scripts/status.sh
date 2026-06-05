#!/usr/bin/env bash
set -euo pipefail

RED='\033[0;31m'; YELLOW='\033[0;33m'; GREEN='\033[0;32m'; CYAN='\033[0;36m'; BOLD='\033[1m'; NC='\033[0m'

usage() {
  echo "Usage: $(basename "$0") [--help]"
  echo "Show status of all Docker containers (state, health, uptime)."
  exit 0
}

[[ "${1:-}" == "--help" || "${1:-}" == "-h" ]] && usage

printf "${CYAN}${BOLD}%-45s %-12s %-20s %s${NC}\n" "CONTAINER" "STATE" "HEALTH" "STATUS"
printf '%0.s-' {1..100}; echo

docker ps -a --format '{{.Names}}\t{{.State}}\t{{.Status}}' \
  | sort \
  | while IFS=$'\t' read -r name state status; do
      health=$(docker inspect --format='{{if .State.Health}}{{.State.Health.Status}}{{else}}-{{end}}' "$name" 2>/dev/null || echo "-")
      case "$state" in
        running)  color="$GREEN" ;;
        exited)   color="$RED" ;;
        *)        color="$YELLOW" ;;
      esac
      printf "${color}%-45s %-12s %-20s %s${NC}\n" "$name" "$state" "$health" "$status"
    done
