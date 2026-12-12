#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# Smoke test: verifies that every functional component answers.
# Usage: ./scripts/smoke-test.sh
# Exit code 0 = all checks passed.
# ---------------------------------------------------------------------------
set -uo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR" || exit 1

[[ -f .env ]] || { echo "Missing .env; run ./scripts/setup.sh first."; exit 1; }
# shellcheck disable=SC1091
set -a; source .env; set +a

BASE_TICKET="http://127.0.0.1:${TICKET_PORT}"
BASE_WIKI="http://127.0.0.1:${WIKI_PORT}"
BASE_STATUS="http://127.0.0.1:${STATUS_PORT}"
BASE_MAIL="http://127.0.0.1:${MAILPIT_UI_PORT}"

PASS=0
FAIL=0

pass() { printf '\033[0;32m[PASS]\033[0m %s\n' "$*"; PASS=$((PASS+1)); }
fail() { printf '\033[0;31m[FAIL]\033[0m %s\n' "$*"; FAIL=$((FAIL+1)); }

check_http() {
  local name="$1" url="$2" expected="$3" body
  body="$(curl -fsS --max-time 15 "$url" 2>/dev/null)"
  if [[ $? -eq 0 && -n "$body" ]]; then
    pass "$name bereikbaar ($url)"
  else
    fail "$name niet bereikbaar ($url, verwacht $expected)"
  fi
}

echo "== Container status =="
for svc in db ticketing wiki status mailpit; do
  state="$(docker compose ps --status running --services 2>/dev/null | grep -x "$svc" || true)"
  if [[ -n "$state" ]]; then pass "container $svc draait"; else fail "container $svc draait niet"; fi
done

echo
echo "== Database =="
if docker compose exec -T db mariadb -uroot -p"${DB_ROOT_PASSWORD}" -Nse 'SELECT 1' >/dev/null 2>&1; then
  pass "MariaDB accepteert queries"
else
  fail "MariaDB query mislukt"
fi

for dbname in "${OST_DB_NAME}" "${BOOKSTACK_DB_NAME}"; do
  count="$(docker compose exec -T db mariadb -uroot -p"${DB_ROOT_PASSWORD}" -Nse "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${dbname}'" 2>/dev/null | tr -d '[:space:]')"
  if [[ "${count:-0}" -gt 0 ]]; then
    pass "database '$dbname' bevat $count tabellen"
  else
    fail "database '$dbname' is leeg of bestaat niet"
  fi
done

echo
echo "== Applicaties =="
check_http "osTicket" "$BASE_TICKET/" "200"
code="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 15 "$BASE_WIKI/status" || true)"
if [[ "$code" == "200" ]] && grep -q '"database":true' <<<"$(curl -fsS --max-time 15 "$BASE_WIKI/status")"; then
  pass "BookStack /status meldt database=true"
else
  fail "BookStack /status onverwacht (HTTP $code)"
fi
check_http "Gatus dashboard" "$BASE_STATUS/" "200"
check_http "Mailpit UI" "$BASE_MAIL/" "200"

echo
echo "== Statusmonitoring =="
status_json="$(curl -fsS --max-time 15 "$BASE_STATUS/api/v1/endpoints/statuses" 2>/dev/null || true)"
if [[ -n "$status_json" ]]; then
  endpoints="$(printf '%s' "$status_json" | grep -o '"name":"[^"]*"' | wc -l | tr -d ' ')"
  if [[ "$endpoints" -ge 4 ]]; then
    pass "Gatus monitort $endpoints endpoints"
  else
    fail "Gatus monitort slechts $endpoints endpoints"
  fi
  if command -v jq >/dev/null 2>&1; then
    # After a restore or restart, the last stored result can still be the old
    # red one until Gatus performs its next check. Give it up to 90 seconds.
    unhealthy="1"
    deadline=$((SECONDS + 90))
    while (( SECONDS < deadline )); do
      status_json="$(curl -fsS --max-time 15 "$BASE_STATUS/api/v1/endpoints/statuses" 2>/dev/null || true)"
      if [[ -n "$status_json" ]]; then
        unhealthy="$(printf '%s' "$status_json" | jq '[.[] | select((.results | length) > 0 and .results[-1].success == false)] | length')"
        [[ "$unhealthy" == "0" ]] && break
      fi
      sleep 5
    done
    if [[ "$unhealthy" == "0" ]]; then pass "alle Gatus-endpoints zijn groen"; else fail "$unhealthy Gatus-endpoint(s) rood"; fi
  fi
else
  fail "Gatus API niet bereikbaar"
fi

echo
echo "== Mail (bonus) =="
mail_json="$(curl -fsS --max-time 15 "$BASE_MAIL/api/v1/messages" 2>/dev/null || true)"
if [[ -n "$mail_json" ]]; then
  total="$(printf '%s' "$mail_json" | sed -n 's/.*"total":\([0-9]*\).*/\1/p' | head -n1)"
  pass "Mailpit API bereikbaar (berichten in inbox: ${total:-0})"
else
  fail "Mailpit API niet bereikbaar"
fi

echo
printf 'Resultaat: %d geslaagd, %d mislukt.\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
