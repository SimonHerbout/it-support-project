#!/usr/bin/env bash
# Print the URLs of the running stack based on .env.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR" || exit 1

if [[ ! -f .env ]]; then
  echo "Geen .env gevonden. Voer eerst ./scripts/setup.sh uit." >&2
  exit 1
fi

# shellcheck disable=SC1091
set -a; source .env; set +a

HOST="${PUBLIC_HOST:?PUBLIC_HOST ontbreekt in .env; stel het in of voer ./scripts/setup.sh opnieuw uit}"
TICKET_PORT="${TICKET_PORT:-8090}"
WIKI_PORT="${WIKI_PORT:-8081}"
STATUS_PORT="${STATUS_PORT:-8082}"
MAILPIT_PORT="${MAILPIT_UI_PORT:-8025}"

if [[ "$HOST" == "localhost" ]]; then
  echo "Let op: PUBLIC_HOST=localhost. Dit werkt alleen in een browser op de"
  echo "Docker-host zelf. Stel PUBLIC_HOST in op het IP of de DNS-naam van de"
  echo "host als je van een andere machine werkt."
  echo
fi

cat <<EOF
osTicket (tickets)   : http://${HOST}:${TICKET_PORT}
osTicket (agent)     : http://${HOST}:${TICKET_PORT}/scp/
BookStack (wiki)     : http://${HOST}:${WIKI_PORT}
Gatus (status)       : http://${HOST}:${STATUS_PORT}
Mailpit (mail)       : http://${HOST}:${MAILPIT_PORT}
EOF
