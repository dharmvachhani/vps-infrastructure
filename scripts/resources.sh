#!/usr/bin/env bash
set -euo pipefail

RED='\033[0;31m'; YELLOW='\033[0;33m'; GREEN='\033[0;32m'; CYAN='\033[0;36m'; BOLD='\033[1m'; NC='\033[0m'

usage() {
  cat <<EOF
Usage: $(basename "$0") [--watch] [--help]

Show CPU and memory usage per container vs their configured limits.
Color coding: green <60%, yellow 60-80%, red >80% memory.

Options:
  --watch, -w    Refresh every 3 seconds (Ctrl+C to stop)
EOF
  exit 0
}

WATCH=false
while [[ $# -gt 0 ]]; do
  case "$1" in
    --help|-h)   usage ;;
    --watch|-w)  WATCH=true ;;
    *) echo "Unknown option: $1"; usage ;;
  esac
  shift
done

show_stats() {
  echo -e "${CYAN}${BOLD}=== Container Resources ===${NC}"
  printf "%-45s %-10s %-18s %-10s %s\n" "CONTAINER" "CPU%" "MEM USED" "MEM%" "MEM LIMIT"
  printf '%0.s-' {1..100}; echo

  docker stats --no-stream --format '{{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.MemPerc}}' \
    | sort \
    | while IFS=$'\t' read -r name cpu mem_usage mem_pct; do
        # Strip % and decimal for threshold comparison
        pct_int="${mem_pct//%/}"
        pct_int="${pct_int%%.*}"

        if   [[ "$pct_int" -ge 80 ]] 2>/dev/null; then color="$RED"
        elif [[ "$pct_int" -ge 60 ]] 2>/dev/null; then color="$YELLOW"
        else color="$GREEN"
        fi

        # Split "123MiB / 512MiB" into used and limit
        used="${mem_usage%% /*}"
        limit="${mem_usage##*/ }"

        printf "${color}%-45s %-10s %-18s %-10s %s${NC}\n" \
          "$name" "$cpu" "$used" "$mem_pct" "$limit"
      done

  echo
  echo -e "  ${GREEN}●${NC} < 60%   ${YELLOW}●${NC} 60–80%   ${RED}●${NC} > 80% (critical)"
}

if $WATCH; then
  while true; do
    clear
    show_stats
    echo
    echo "Refreshing every 3s — Ctrl+C to stop"
    sleep 3
  done
else
  show_stats
fi
