#!/usr/bin/env bash
set -euo pipefail

# RabbitMQ backup: exports broker definitions (users, vhosts, queues, exchanges,
# bindings, policies). This is the durable config; message bodies are NOT included
# (persistent messages live in the rabbitmq_data volume).

SVC_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=../backup-common.sh
source "$SVC_DIR/../backup-common.sh"

# shellcheck disable=SC1091
[ -f "$SVC_DIR/.env" ] && { set -a; . "$SVC_DIR/.env"; set +a; }

CONTAINER="rabbitmq"
dir="$(bk_dir rabbitmq)"
outfile="$dir/rabbitmq_$(bk_stamp).definitions.json.gz"

bk_require_container "$CONTAINER"

echo "[backup:rabbitmq] Exporting definitions -> $outfile"
docker exec "$CONTAINER" rabbitmqctl export_definitions /tmp/definitions.json >/dev/null
docker exec "$CONTAINER" cat /tmp/definitions.json | gzip > "$outfile"
docker exec "$CONTAINER" rm -f /tmp/definitions.json || true

bk_finalize rabbitmq "$dir" "$outfile"
