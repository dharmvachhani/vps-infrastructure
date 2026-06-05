#!/usr/bin/env bash
set -euo pipefail

CYAN='\033[0;36m'; GREEN='\033[0;32m'; RED='\033[0;31m'; YELLOW='\033[0;33m'; BOLD='\033[1m'; NC='\033[0m'
FORMBOOST_NETS="server-net backend-net"

usage() {
  cat <<EOF
Usage: $(basename "$0") [command] [args] [--help]

Commands:
  list                   Show containers on each Formboost Docker network (default)
  ping <from> <to>       Test network connectivity between two containers
  ports                  Show all published host port bindings

Examples:
  $(basename "$0")                                     # list network members
  $(basename "$0") ping prod-core-backend mysql        # connectivity test
  $(basename "$0") ports                               # host port bindings
EOF
  exit 0
}

CMD="list"
ARGS=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --help|-h) usage ;;
    list|ping|ports) CMD="$1" ;;
    *) ARGS+=("$1") ;;
  esac
  shift
done

case "$CMD" in
  list)
    for net in $FORMBOOST_NETS; do
      echo -e "${CYAN}${BOLD}=== Network: $net ===${NC}"
      if docker network inspect "$net" >/dev/null 2>&1; then
        docker network inspect "$net" | python3 -c "
import json, sys
data = json.load(sys.stdin)[0]
containers = data.get('Containers', {})
if not containers:
    print('  (no containers attached)')
else:
    print(f\"  {'CONTAINER':<42} IP\")
    print('  ' + '-' * 58)
    for _, info in sorted(containers.items(), key=lambda x: x[1].get('Name','')):
        name = info.get('Name', '?')
        ip   = info.get('IPv4Address', '?').split('/')[0]
        print(f'  {name:<42} {ip}')
"
      else
        echo -e "  ${YELLOW}Network '$net' does not exist yet${NC}"
      fi
      echo
    done
    ;;

  ping)
    FROM="${ARGS[0]:-}"
    TO="${ARGS[1]:-}"
    [[ -z "$FROM" || -z "$TO" ]] && { echo "Usage: $(basename "$0") ping <from-container> <to-container>"; exit 1; }

    echo "Testing: $FROM → $TO"

    for cname in "$FROM" "$TO"; do
      if ! docker inspect "$cname" >/dev/null 2>&1; then
        echo -e "${RED}Container '$cname' not found${NC}"
        exit 1
      fi
    done

    if docker exec "$FROM" sh -c 'command -v ping >/dev/null 2>&1'; then
      echo "Method: ICMP ping (3 packets)"
      docker exec "$FROM" ping -c 3 "$TO" \
        && echo -e "${GREEN}REACHABLE${NC}" \
        || echo -e "${RED}UNREACHABLE${NC}"
    elif docker exec "$FROM" sh -c 'command -v nc >/dev/null 2>&1'; then
      echo -e "${YELLOW}Note: ping unavailable — probing TCP port 80 only. Result may be false-negative for non-HTTP services (MySQL 3306, RabbitMQ 5672, etc.)${NC}"
      echo "Method: nc TCP port 80"
      docker exec "$FROM" nc -z -w3 "$TO" 80 \
        && echo -e "${GREEN}PORT 80 OPEN (DNS resolves and TCP connects)${NC}" \
        || echo -e "${YELLOW}PORT 80 CLOSED or UNREACHABLE (try ping manually for ICMP check)${NC}"
    else
      echo -e "${YELLOW}No ping or nc available in '$FROM' — cannot test${NC}"
      exit 1
    fi
    ;;

  ports)
    echo -e "${CYAN}${BOLD}=== Published Port Bindings ===${NC}"
    printf "%-45s %s\n" "CONTAINER" "HOST PORTS"
    printf '%0.s-' {1..80}; echo
    docker ps --format '{{.Names}}\t{{.Ports}}' \
      | sort \
      | while IFS=$'\t' read -r name ports; do
          [[ -z "$ports" ]] && ports="-"
          printf "%-45s %s\n" "$name" "$ports"
        done
    ;;
esac
