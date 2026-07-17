# Restore Runbook

Backups live under `/opt/backups/<service>/` (configurable via `BACKUP_ROOT`).
Each file is gzip-compressed and timestamped `*_YYYYMMDD_HHMMSS.*`.

Pick the file you want with `ls -1t /opt/backups/<service>/`.

## MySQL

Restores **all databases** from a full dump. This overwrites existing data.

```bash
# 1. Make sure the mysql container is running and .env has MYSQL_ROOT_PASSWORD
cd services/mysql && set -a && . .env && set +a

# 2. Stream the chosen dump back in
gunzip -c /opt/backups/mysql/mysql_YYYYMMDD_HHMMSS.sql.gz \
  | docker exec -i mysql sh -c "exec mysql -uroot -p'$MYSQL_ROOT_PASSWORD'"
```

## Redis

Redis loads its RDB file at startup, so restore = replace the file, then restart.

```bash
cd services/redis && set -a && . .env && set +a

# Stop writes, drop the dump in place, restart the container
gunzip -c /opt/backups/redis/redis_YYYYMMDD_HHMMSS.rdb.gz > /tmp/dump.rdb
docker cp /tmp/dump.rdb redis:/data/dump.rdb
docker compose restart redis
rm -f /tmp/dump.rdb
```

> Note: the backup captures the RDB snapshot. AOF (`appendonly yes`) is the live
> persistence; after restoring the RDB, Redis rebuilds state from it on restart.

## RabbitMQ

The backup is a **definitions** export (users, vhosts, queues, exchanges,
bindings, policies) — not message bodies. Import it into a running broker:

```bash
gunzip -c /opt/backups/rabbitmq/rabbitmq_YYYYMMDD_HHMMSS.definitions.json.gz \
  > /tmp/definitions.json
docker cp /tmp/definitions.json rabbitmq:/tmp/definitions.json
docker exec rabbitmq rabbitmqctl import_definitions /tmp/definitions.json
rm -f /tmp/definitions.json
```

To recover persistent **messages**, restore the `rabbitmq_data` Docker volume
from a filesystem/volume backup instead — definitions alone do not include them.

## Verifying a backup without restoring

```bash
gunzip -t /opt/backups/<service>/<file>      # integrity check (gzip)
```
