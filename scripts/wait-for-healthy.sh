#!/usr/bin/env bash
# Wait until every container with a healthcheck reports "healthy".
# Containers without a healthcheck only need to be running.
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR" || exit 1

TIMEOUT="${1:-300}"
INTERVAL=5
elapsed=0

while :; do
  all_ok=true
  summary=""
  while IFS= read -r id; do
    [[ -z "$id" ]] && continue
    name="$(docker inspect "$id" --format '{{.Name}}' | sed 's#^/##')"
    state="$(docker inspect "$id" --format '{{.State.Status}}')"
    health="$(docker inspect "$id" --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}')"

    case "$health" in
      healthy|none)
        if [[ "$state" != "running" ]]; then all_ok=false; fi
        ;;
      starting)
        all_ok=false
        ;;
      unhealthy)
        all_ok=false
        ;;
      *)
        all_ok=false
        ;;
    esac
    summary+="  ${name}: state=${state} health=${health}\n"
  done < <(docker compose ps -q)

  if $all_ok; then
    printf 'All containers are running and healthy.\n'
    printf '%b' "$summary"
    exit 0
  fi

  if (( elapsed >= TIMEOUT )); then
    printf 'Timed out after %ss waiting for healthy containers.\n' "$TIMEOUT" >&2
    printf '%b' "$summary" >&2
    exit 1
  fi

  sleep "$INTERVAL"
  elapsed=$((elapsed + INTERVAL))
done
