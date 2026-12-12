#!/bin/bash
# ---------------------------------------------------------------------------
# Creates the BookStack database and user on first MariaDB initialisation.
#
# MariaDB's official entrypoint executes every *.sh file in
# /docker-entrypoint-initdb.d exactly once, when the data directory is empty.
# The main database/user (osTicket) is created by the MARIADB_* variables.
# ---------------------------------------------------------------------------
set -euo pipefail

: "${BOOKSTACK_DB_NAME:?BOOKSTACK_DB_NAME is required}"
: "${BOOKSTACK_DB_USER:?BOOKSTACK_DB_USER is required}"
: "${BOOKSTACK_DB_PASSWORD:?BOOKSTACK_DB_PASSWORD is required}"

# Use a quoted heredoc for the SQL structure and pass values through the
# environment to avoid shell interpolation inside the SQL statement.
mariadb --protocol=socket -uroot -p"${MARIADB_ROOT_PASSWORD}" <<EOSQL
CREATE DATABASE IF NOT EXISTS \`${BOOKSTACK_DB_NAME}\`
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

CREATE USER IF NOT EXISTS '${BOOKSTACK_DB_USER}'@'%'
  IDENTIFIED BY '${BOOKSTACK_DB_PASSWORD}';

ALTER USER '${BOOKSTACK_DB_USER}'@'%'
  IDENTIFIED BY '${BOOKSTACK_DB_PASSWORD}';

GRANT ALL PRIVILEGES ON \`${BOOKSTACK_DB_NAME}\`.*
  TO '${BOOKSTACK_DB_USER}'@'%';

FLUSH PRIVILEGES;
EOSQL

echo "[init] BookStack database '${BOOKSTACK_DB_NAME}' and user '${BOOKSTACK_DB_USER}' are ready."
