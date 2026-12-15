#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# Restore a backup created by scripts/backup.sh.
#
#   ./scripts/restore.sh backups/20260101T120000Z
#   ./scripts/restore.sh backups/20260101T120000Z --yes
#
# WARNING: this stops the stack and REPLACES the current databases,
# BookStack config/uploads, osTicket attachments, Gatus history and Mailpit
# messages with the contents of the backup.
# ---------------------------------------------------------------------------
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR" || exit 1

[[ -f .env ]] || { echo "Missing .env; run ./scripts/setup.sh first."; exit 1; }
# shellcheck disable=SC1091
set -a; source .env; set +a

BACKUP_DIR="${1:-}"
CONFIRM="${2:-}"
[[ -n "$BACKUP_DIR" ]] || { echo "Usage: $0 backups/<timestamp> [--yes]"; exit 1; }
[[ -d "$BACKUP_DIR" ]] || { echo "Backup directory not found: $BACKUP_DIR"; exit 1; }
[[ -f "${BACKUP_DIR}/databases.sql.gz" ]] || { echo "databases.sql.gz missing in $BACKUP_DIR"; exit 1; }

if [[ "$CONFIRM" != "--yes" ]]; then
  echo "This will REPLACE all data of the IT Support stack with:"
  echo "  $BACKUP_DIR"
  read -r -p "Type 'RESTORE' to continue: " answer
  [[ "$answer" == "RESTORE" ]] || { echo "Aborted."; exit 1; }
fi

PROJECT="${COMPOSE_PROJECT_NAME:-it-support}"

restore_volume() {
  local logical="$1"
  local volume="${PROJECT}_${logical}"
  local archive="${BACKUP_DIR}/${logical}.tar.gz"
  [[ -f "$archive" ]] || { echo "  - $archive not found, skipping"; return; }
  if ! docker volume inspect "$volume" >/dev/null 2>&1; then
    echo "  - volume $volume does not exist, skipping"
    return
  fi
  echo "  - restoring $volume"
  docker run --rm \
    -v "${volume}:/data" \
    -v "$(cd "$BACKUP_DIR" && pwd):/backup:ro" \
    alpine:3.21.10 sh -c "find /data -mindepth 1 -maxdepth 1 -exec rm -rf {} +; tar xzf /backup/${logical}.tar.gz -C /data"
}

echo "[1/4] Stopping stack..."
docker compose down --remove-orphans

echo "[2/4] Starting database..."
docker compose up -d db
for _ in $(seq 1 60); do
  health="$(docker inspect --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$(docker compose ps -q db)" 2>/dev/null || true)"
  [[ "$health" == "healthy" ]] && break
  sleep 2
done
[[ "$health" == "healthy" ]] || { echo "Database did not become healthy."; exit 1; }

echo "[3/4] Restoring databases..."
gunzip -c "${BACKUP_DIR}/databases.sql.gz" | \
  docker compose exec -T db mariadb -uroot -p"${DB_ROOT_PASSWORD}"

echo "      Restoring persistent volumes..."
restore_volume "bookstack-config"
restore_volume "osticket-attachments"
restore_volume "gatus-data"
restore_volume "mailpit-data"

echo "[4/4] Starting the full stack..."
docker compose up -d --wait --wait-timeout 480
echo "Restore completed from ${BACKUP_DIR}."
