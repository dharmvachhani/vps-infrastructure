#!/bin/bash

# -------------------------
# Docker MySQL Backup Script
# -------------------------

# Container name
MYSQL_CONTAINER="mysql"

# Backup directory on host
BACKUP_DIR="/opt/backups/mysql"
mkdir -p "$BACKUP_DIR"

# Date format for backup file
DATE=$(date +"%Y%m%d_%H%M%S")
BACKUP_FILE="$BACKUP_DIR/mysql_backup_$DATE.sql"

# Run mysqldump inside container
echo "Starting backup from container $MYSQL_CONTAINER..."
docker exec $MYSQL_CONTAINER sh -c "exec mysqldump --all-databases -uroot -p'super_secure_root_password'" > "$BACKUP_FILE"

if [ $? -eq 0 ]; then
  echo "Backup completed successfully: $BACKUP_FILE"
else
  echo "Backup failed!"
  exit 1
fi

# Optional: keep last 7 backups
echo "Pruning old backups..."
ls -1t $BACKUP_DIR/mysql_backup_*.sql | tail -n +8 | xargs -r rm --

echo "Done."
