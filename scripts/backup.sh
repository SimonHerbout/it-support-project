#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# Create a consistent backup of the databases and persistent volumes.
#
#   ./scripts/backup.sh
#
# Output: backups/<UTC timestamp>/
#   databases.sql.gz
#   bookstack-config.tar.gz
#   osticket-attachments.tar.gz
#   gatus-data.tar.gz
#   mailpit-data.tar.gz
#   MANIFEST.txt
#
# The database dump uses --single-transaction so InnoDB tables stay
# consistent without stopping the stack.
# ---------------------------------------------------------------------------
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR" || exit 1

[[ -f .env ]] || { echo "Missing .env; run ./scripts/setup.sh first."; exit 1; }
# shellcheck disable=SC1091
set -a; source .env; set +a

PROJECT="${COMPOSE_PROJECT_NAME:-it-support}"
BACKUP_ROOT="${BACKUP_ROOT:-backups}"
STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
DEST="${BACKUP_ROOT}/${STAMP}"
mkdir -p "$DEST"

echo "[1/3] Database dump..."
docker compose exec -T db mariadb-dump \
  -uroot -p"${DB_ROOT_PASSWORD}" \
  --single-transaction --quick --routines --triggers \
  --databases "${OST_DB_NAME}" "${BOOKSTACK_DB_NAME}" \
  | gzip -9 > "${DEST}/databases.sql.gz"

echo "[2/3] Persistent volumes..."
backup_volume() {
  local logical="$1"
  local volume="${PROJECT}_${logical}"
  if ! docker volume inspect "$volume" >/dev/null 2>&1; then
    echo "  - volume $volume not found, skipping"
    return
  fi
  echo "  - $volume"
  docker run --rm \
    -v "${volume}:/data:ro" \
    -v "$(cd "$DEST" && pwd):/backup" \
    alpine:3.21.10 sh -c "tar czf /backup/${logical}.tar.gz -C /data ."
}

backup_volume "bookstack-config"
backup_volume "osticket-attachments"
backup_volume "gatus-data"
backup_volume "mailpit-data"

echo "[3/3] Manifest..."
cat > "${DEST}/MANIFEST.txt" <<EOF
IT Support Stack backup
Created : ${STAMP}
Host    : $(hostname)
Project : ${PROJECT}
Compose : $(docker compose version --short 2>/dev/null || echo unknown)
Images  :
$(docker compose images --format '  {{.Service}} {{.Image}} {{.ID}}' 2>/dev/null || true)

Restore with: ./scripts/restore.sh ${DEST}
EOF

echo
echo "Backup created: ${DEST}"
du -sh "$DEST" 2>/dev/null || true
