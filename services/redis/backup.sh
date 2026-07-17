#!/usr/bin/env bash
set -euo pipefail

# Redis backup: triggers a synchronous save and copies the RDB dump out.
# Password is read from this directory's .env (never hardcoded).

SVC_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=../backup-common.sh
source "$SVC_DIR/../backup-common.sh"

# shellcheck disable=SC1091
[ -f "$SVC_DIR/.env" ] && { set -a; . "$SVC_DIR/.env"; set +a; }
: "${REDIS_PASSWORD:?REDIS_PASSWORD not set (create $SVC_DIR/.env from .env.example)}"

CONTAINER="redis"
dir="$(bk_dir redis)"
outfile="$dir/redis_$(bk_stamp).rdb.gz"

bk_require_container "$CONTAINER"

echo "[backup:redis] Triggering SAVE"
docker exec "$CONTAINER" redis-cli -a "$REDIS_PASSWORD" --no-auth-warning SAVE >/dev/null

echo "[backup:redis] Copying dump.rdb -> $outfile"
docker exec "$CONTAINER" cat /data/dump.rdb | gzip > "$outfile"

bk_finalize redis "$dir" "$outfile"
