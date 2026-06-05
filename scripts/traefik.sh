#!/usr/bin/env bash
set -euo pipefail

TRAEFIK_API="${TRAEFIK_API:-http://localhost:8080}"
RED='\033[0;31m'; YELLOW='\033[0;33m'; GREEN='\033[0;32m'; CYAN='\033[0;36m'; BOLD='\033[1m'; NC='\033[0m'

usage() {
  cat <<EOF
Usage: $(basename "$0") [command] [--api URL] [--help]

Commands:
  routers      List all HTTP routers with rule and TLS status (default)
  services     List all HTTP services and their load balancer servers
  middlewares  List all configured middlewares
  certs        Show TLS/ACME certificate overview

Options:
  --api URL    Traefik API base URL (default: http://localhost:8080)
               Override with env var TRAEFIK_API.

Examples:
  $(basename "$0")                   # show routers
  $(basename "$0") certs             # TLS certificate info
  $(basename "$0") routers --api http://traefik-host:8080
EOF
  exit 0
}

CMD="routers"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --help|-h)   usage ;;
    --api)       TRAEFIK_API="${2:?'--api requires a URL'}"; shift ;;
    routers|services|middlewares|certs) CMD="$1" ;;
    *) echo "Unknown argument: $1"; usage ;;
  esac
  shift
done

api_get() {
  local path="$1"
  curl -sf "${TRAEFIK_API}/api/${path}" 2>/dev/null \
    || { echo "ERROR: Cannot reach Traefik API at ${TRAEFIK_API}" >&2; echo "Is Traefik running? Is port 8080 accessible?" >&2; return 1; }
}

case "$CMD" in
  routers)
    echo -e "${CYAN}${BOLD}=== Traefik HTTP Routers ===${NC}"
    printf "%-42s %-10s %-6s %s\n" "NAME" "STATUS" "TLS" "RULE"
    printf '%0.s-' {1..100}; echo
    api_get "http/routers" | python3 -c "
import json, sys
try:
    routers = json.load(sys.stdin)
except json.JSONDecodeError as e:
    print(f'ERROR: Invalid JSON from Traefik API: {e}', file=sys.stderr)
    sys.exit(1)
if not isinstance(routers, list):
    print(f'ERROR: Expected array from API, got: {type(routers).__name__}', file=sys.stderr)
    sys.exit(1)
for r in sorted(routers, key=lambda x: x.get('name', '')):
    name   = r.get('name', '?')[:40]
    status = r.get('status', '?')
    tls    = 'yes' if r.get('tls') else 'no'
    rule   = r.get('rule', '?')
    print(f'{name:<42} {status:<10} {tls:<6} {rule}')
"
    ;;

  services)
    echo -e "${CYAN}${BOLD}=== Traefik HTTP Services ===${NC}"
    printf "%-42s %-12s %s\n" "NAME" "TYPE" "LOAD BALANCER SERVERS"
    printf '%0.s-' {1..100}; echo
    api_get "http/services" | python3 -c "
import json, sys
try:
    svcs = json.load(sys.stdin)
except json.JSONDecodeError as e:
    print(f'ERROR: Invalid JSON from Traefik API: {e}', file=sys.stderr)
    sys.exit(1)
if not isinstance(svcs, list):
    print(f'ERROR: Expected array from API, got: {type(svcs).__name__}', file=sys.stderr)
    sys.exit(1)
for s in sorted(svcs, key=lambda x: x.get('name', '')):
    name    = s.get('name', '?')[:40]
    stype   = s.get('type', '?')
    servers = s.get('loadBalancer', {}).get('servers', [])
    urls    = ', '.join(srv.get('url', '') for srv in servers) if servers else '-'
    print(f'{name:<42} {stype:<12} {urls}')
"
    ;;

  middlewares)
    echo -e "${CYAN}${BOLD}=== Traefik Middlewares ===${NC}"
    printf "%-42s %-10s %s\n" "NAME" "STATUS" "TYPE"
    printf '%0.s-' {1..100}; echo
    api_get "http/middlewares" | python3 -c "
import json, sys
try:
    mws = json.load(sys.stdin)
except json.JSONDecodeError as e:
    print(f'ERROR: Invalid JSON from Traefik API: {e}', file=sys.stderr)
    sys.exit(1)
if not isinstance(mws, list):
    print(f'ERROR: Expected array from API, got: {type(mws).__name__}', file=sys.stderr)
    sys.exit(1)
for m in sorted(mws, key=lambda x: x.get('name', '')):
    name   = m.get('name', '?')[:40]
    status = m.get('status', '?')
    mtype  = m.get('type', '?')
    print(f'{name:<42} {status:<10} {mtype}')
"
    ;;

  certs)
    echo -e "${CYAN}${BOLD}=== TLS Overview ===${NC}"
    echo "Fetching from Traefik overview..."
    api_get "overview" | python3 -c "
import json, sys
try:
    data = json.load(sys.stdin)
except json.JSONDecodeError as e:
    print(f'ERROR: Invalid JSON from Traefik API: {e}', file=sys.stderr)
    sys.exit(1)
features = data.get('features', {})
print(json.dumps(features, indent=2))
print()
print('Tip: For full cert details, inspect acme.json on the server:')
print('  cat /path/to/acme.json | python3 -m json.tool | grep -A5 domain')
"
    ;;
esac
