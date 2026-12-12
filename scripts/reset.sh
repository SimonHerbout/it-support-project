#!/usr/bin/env bash
# Stop the stack and remove ALL containers, networks and named volumes.
# This permanently deletes tickets, wiki pages, uploads and status history.
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR" || exit 1

if [[ "${1:-}" != "--yes" ]]; then
  echo "This deletes ALL IT Support data (containers + volumes)."
  read -r -p "Type 'DELETE' to continue: " answer
  [[ "$answer" == "DELETE" ]] || { echo "Aborted."; exit 1; }
fi

docker compose down -v --remove-orphans
echo "Stack and volumes removed. Run ./scripts/setup.sh to start fresh."
