#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# Demonstrates the bonus e-mail alerting:
#   1. stops the ticketing container
#   2. waits until Gatus reports it as down
#   3. checks that Mailpit received the alert e-mail
#   4. starts the container again and waits for recovery
#
# Usage: ./scripts/test-alert.sh [timeout-seconds]
# The stack is restored automatically, even if the script fails.
# ---------------------------------------------------------------------------
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR" || exit 1

[[ -f .env ]] || { echo "Missing .env; run ./scripts/setup.sh first."; exit 1; }
# shellcheck disable=SC1091
set -a; source .env; set +a

TIMEOUT="${1:-180}"
BASE_STATUS="http://127.0.0.1:${STATUS_PORT}"
BASE_MAIL="http://127.0.0.1:${MAILPIT_UI_PORT}"

# shellcheck disable=SC2317,SC2329  # invoked indirectly by trap
cleanup() {
  echo "Restoring ticketing container..."
  docker compose start ticketing >/dev/null 2>&1 || true
}
trap cleanup EXIT

mail_before="$(curl -fsS "$BASE_MAIL/api/v1/messages" | sed -n 's/.*"total":\([0-9]*\).*/\1/p' | head -n1)"
mail_before="${mail_before:-0}"
echo "Mailpit messages before test: $mail_before"

echo "Stopping ticketing..."
docker compose stop ticketing >/dev/null

echo "Waiting up to ${TIMEOUT}s for Gatus to mark osTicket as down and send an e-mail..."
elapsed=0
down=0
while (( elapsed < TIMEOUT )); do
  json="$(curl -fsS "$BASE_STATUS/api/v1/endpoints/statuses" 2>/dev/null || true)"
  if [[ -n "$json" ]] && command -v jq >/dev/null 2>&1; then
    if printf '%s' "$json" | jq -e '.[] | select(.name | test("osTicket")) | .results[-1].success == false' >/dev/null 2>&1; then
      down=1
      break
    fi
  else
    # Fallback: poll the status page text
    if grep -qi 'osTicket.*UNHEALTHY\|UNHEALTHY.*osTicket' <<<"$(curl -fsS "$BASE_STATUS/" 2>/dev/null)"; then
      down=1
      break
    fi
  fi
  sleep 5
  elapsed=$((elapsed + 5))
done
[[ "$down" == "1" ]] || { echo "Gatus did not report the failure in time."; exit 1; }
echo "Gatus reports osTicket as down."

echo "Waiting for the alert e-mail (failure threshold = 2)..."
mail_after="$mail_before"
elapsed=0
while (( elapsed < TIMEOUT )); do
  mail_after="$(curl -fsS "$BASE_MAIL/api/v1/messages" | sed -n 's/.*"total":\([0-9]*\).*/\1/p' | head -n1)"
  mail_after="${mail_after:-0}"
  if (( mail_after > mail_before )); then
    break
  fi
  sleep 5
  elapsed=$((elapsed + 5))
done

echo "Mailpit messages after failure: $mail_after"
if (( mail_after > mail_before )); then
  echo "PASS: alert e-mail received in Mailpit (open http://127.0.0.1:${MAILPIT_UI_PORT})."
else
  echo "FAIL: Gatus failure detected, but no new mail arrived."
  exit 1
fi

echo "Starting ticketing again..."
docker compose start ticketing >/dev/null
trap - EXIT

echo "Waiting for recovery (Gatus success-threshold = 2)..."
elapsed=0
while (( elapsed < TIMEOUT )); do
  json="$(curl -fsS "$BASE_STATUS/api/v1/endpoints/statuses" 2>/dev/null || true)"
  if [[ -n "$json" ]] && command -v jq >/dev/null 2>&1; then
    if printf '%s' "$json" | jq -e '.[] | select(.name | test("osTicket")) | .results[-1].success == true' >/dev/null 2>&1; then
      echo "PASS: osTicket is healthy again."
      exit 0
    fi
  fi
  sleep 5
  elapsed=$((elapsed + 5))
done
echo "Recovery not confirmed within ${TIMEOUT}s; check the dashboard."
exit 1
