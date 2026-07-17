#!/usr/bin/env bash
set -euo pipefail

# MySQL backup: dumps all databases from the running container.
# Credentials are read from this directory's .env (never hardcoded).

SVC_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=../backup-common.sh
source "$SVC_DIR/../backup-common.sh"

# shellcheck disable=SC1091
[ -f "$SVC_DIR/.env" ] && { set -a; . "$SVC_DIR/.env"; set +a; }
: "${MYSQL_ROOT_PASSWORD:?MYSQL_ROOT_PASSWORD not set (create $SVC_DIR/.env from .env.example)}"

CONTAINER="mysql"
dir="$(bk_dir mysql)"
outfile="$dir/mysql_$(bk_stamp).sql.gz"

bk_require_container "$CONTAINER"

echo "[backup:mysql] Dumping all databases -> $outfile"
docker exec "$CONTAINER" sh -c \
  "exec mysqldump --all-databases --single-transaction --quick -uroot -p'$MYSQL_ROOT_PASSWORD'" \
  | gzip > "$outfile"

bk_finalize mysql "$dir" "$outfile"
