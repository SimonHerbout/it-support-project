# 04 – Beheer en onderhoud

## 1. Dagelijkse commando's

```bash
make ps                 # status + health van alle containers
make logs               # live logs van alle services
make test               # smoke tests
docker stats --no-stream
```

Selectief:

```bash
docker compose ps
docker compose logs -f --tail=100 ticketing
docker compose logs --since 30m wiki
docker compose restart status
docker compose exec db mariadb -uroot -p"$(grep '^DB_ROOT_PASSWORD=' .env | cut -d= -f2-)" -e 'SHOW DATABASES;'
```

## 2. Containers en verantwoordelijkheden

| Container | Herstartbeleid | Healthcheck | Belangrijkste volume |
|---|---|---|---|
| `itsupport-db` | unless-stopped | MariaDB connect + InnoDB | `db-data` |
| `itsupport-ticketing` | unless-stopped | HTTP `/` | `osticket-attachments` |
| `itsupport-wiki` | unless-stopped | HTTP `/status` | `bookstack-config` |
| `itsupport-status` | unless-stopped | geen (monitort zichzelf niet) | `gatus-data` |
| `itsupport-mailpit` | unless-stopped | `/mailpit readyz` | `mailpit-data` |

`restart: unless-stopped` zorgt dat de stack na een reboot of crash automatisch
terugkomt, tenzij je de container expliciet hebt gestopt.

## 3. Logboeken

- Alle containers loggen naar **stdout/stderr**; Docker bewaart maximaal
  3 × 10 MB per container (`json-file` met rotatie).
- Bekijk logs met `docker compose logs`.
- Voor osTicket staan Apache- en PHP-fouten in de containerlog.
- BookStack logt via s6 naar de containerlog; applicatielogs staan onder
  `/config/log` in het `bookstack-config`-volume.
- Gatus logt naar stdout; zet `GATUS_LOG_LEVEL=DEBUG` in `.env` voor meer
  detail en herstart de container.

```bash
docker compose logs -f --tail=200
docker compose logs ticketing | grep -i error
```

## 4. Updates

De images zijn bewust **vastgepind**. Zo is elke build reproduceerbaar en
ontstaan er geen onverwachte breaking changes.

### 4.1 Procedure

1. Lees de release notes van de nieuwe versie (osTicket, BookStack, MariaDB,
   Gatus, Mailpit).
2. Maak een back-up:

   ```bash
   ./scripts/backup.sh
   ```

3. Pas de tag aan in `compose.yaml` (één service per keer).
4. Pull en herstart:

   ```bash
   docker compose pull <service>
   docker compose up -d <service>
   ```

5. Controleer:

   ```bash
   make ps
   make test
   docker compose logs --since 10m <service>
   ```

6. Test de functionele flow (ticket, wiki-pagina, dashboard).
7. Commit de nieuwe tag en update `CHANGELOG.md`.

### 4.2 Rollback

- Container-image: zet de vorige tag terug en `docker compose up -d <service>`.
- Database: als een nieuwe versie migraties heeft uitgevoerd, is een
  image-rollback niet altijd voldoende. Herstel dan de back-up van vóór de
  update met `./scripts/restore.sh`.
- Maak daarom **altijd eerst een back-up**.

### 4.3 MariaDB

MariaDB-upgrades binnen dezelfde major versie (11.8.x) zijn doorgaans
eenvoudig. Bij een major upgrade: back-up, release notes lezen, eventueel
`MARIADB_AUTO_UPGRADE=1` tijdelijk toevoegen en de container laten upgraden.
Test dit eerst op een kopie van de volumes.

## 5. Back-up

### 5.1 Wat wordt er geback-upt?

`scripts/backup.sh` maakt:

| Bestand | Inhoud |
|---|---|
| `databases.sql.gz` | Consistente dump van `osticket` en `bookstack` |
| `bookstack-config.tar.gz` | BookStack-config, uploads, avatars, logs |
| `osticket-attachments.tar.gz` | Alle ticketbijlagen |
| `gatus-data.tar.gz` | SQLite-uptimehistorie |
| `mailpit-data.tar.gz` | Opgevangen e-mails |
| `MANIFEST.txt` | Tijdstip, host, images en restore-instructie |

De SQL-dump gebruikt `--single-transaction`, zodat de stack blijft draaien en
InnoDB-tabellen consistent zijn.

### 5.2 Automatisch back-uppen

Voorbeeld met cron (dagelijks om 02:30):

```cron
30 2 * * * cd /opt/it-support-project && ./scripts/backup.sh >> backups/backup.log 2>&1
```

Bewaar back-ups **buiten de Docker-host** (NAS, S3, rsync). Een back-up op
dezelfde schijf beschermt niet tegen schijfverlies.

Retentievoorbeeld (14 dagen):

```bash
find backups -mindepth 1 -maxdepth 1 -type d -mtime +14 -exec rm -rf {} +
```

### 5.3 Back-up testen

Een back-up is pas een back-up als het herstel werkt. Test minstens elk
kwartaal:

```bash
./scripts/restore.sh backups/<timestamp>
make test
```

Controleer daarna handmatig:

- een bestaand ticket en bijlage;
- een wiki-pagina en upload;
- de Gatus-historiek;
- de aanwezigheid van mails in Mailpit.

## 6. Herstel

```bash
./scripts/restore.sh backups/20261212T210000Z
```

Het script:

1. vraagt bevestiging (typ `RESTORE`);
2. stopt de stack;
3. start alleen de database en wacht op `healthy`;
4. speelt de SQL-dump terug;
5. vervangt de inhoud van de persistente volumes;
6. start de volledige stack en wacht op healthy.

### 6.1 Disaster recovery-scenario's

| Scenario | Aanpak | Verwachte RTO |
|---|---|---|
| Container crasht | `restart: unless-stopped` herstart automatisch | < 1 min |
| Host reboot | Docker start de containers; volumes blijven | 1–5 min |
| Ticket per ongeluk verwijderd | Restore laatste back-up (gegevensverlies tot laatste back-up) | 10–20 min |
| Database corrupt | Stack stoppen, db starten, dump restoren | 15–30 min |
| Host volledig verloren | Nieuwe host + Docker + repo + restore | 30–60 min |
| Verkeerde update | Vorige image-tag + eventueel restore | 15–30 min |

RPO = frequentie van de back-ups (bij dagelijks: maximaal 24 uur verlies).
RTO = tijd om de dienst te herstellen; bovenstaande waarden zijn richtwaarden
voor deze kleinschalige opstelling.

## 7. Secrets roteren

### 7.1 BookStack APP_KEY

De `APP_KEY` versleutelt sessies en bepaalde gegevens. Roteren maakt bestaande
sessies ongeldig. Voor deze demo is roteren zelden nodig. Als je het toch
doet:

```bash
./scripts/backup.sh
NEW_KEY="base64:$(openssl rand -base64 32)"
sed -i "s|^BOOKSTACK_APP_KEY=.*|BOOKSTACK_APP_KEY=${NEW_KEY}|" .env
docker compose up -d --force-recreate wiki
```

### 7.2 Databasewachtwoorden

De `MARIADB_*`-variabelen worden **alleen bij de eerste initialisatie**
gebruikt. Het wijzigen van `.env` alleen is niet genoeg; pas ook de gebruiker
in MariaDB aan.

```bash
# 1. Nieuw wachtwoord genereren
NEW_PASS="$(openssl rand -hex 24)"

# 2. Wachtwoord in MariaDB wijzigen
docker compose exec db mariadb -uroot -p"$(grep '^DB_ROOT_PASSWORD=' .env | cut -d= -f2-)" \
  -e "ALTER USER 'osticket'@'%' IDENTIFIED BY '${NEW_PASS}'; FLUSH PRIVILEGES;"

# 3. .env aanpassen
sed -i "s|^OST_DB_PASSWORD=.*|OST_DB_PASSWORD=${NEW_PASS}|" .env

# 4. Applicatie opnieuw maken
docker compose up -d --force-recreate ticketing
```

Doe hetzelfde voor `bookstack` en `wiki`. Wijzig rootwachtwoorden alleen via
`ALTER USER 'root'@'localhost' ...` en werk daarna `.env` bij; test direct
daarna `./scripts/backup.sh`.

### 7.3 osTicket-adminwachtwoord

Wijzig het via het agentpaneel (Avatar → My Account → Change Password) of via
de admininterface. Pas daarna eventueel `OST_ADMIN_PASSWORD` in `.env` aan
voor documentatie, maar realiseer je dat osTicket het wachtwoord in de
database bewaart; de env-variabele wordt alleen bij de eerste installatie
gebruikt.

## 8. Schijfgebruik en opschoning

```bash
docker system df
docker volume ls
du -sh backups/*
```

- Verwijder oude back-ups volgens het retentiebeleid.
- `docker image prune` ruimt dangling images op.
- Verwijder **geen** named volumes tenzij je zeker weet dat je de data niet
  meer nodig hebt.
- Mailpit bewaart maximaal 500 berichten (`MP_MAX_MESSAGES`).

## 9. Onderhoudskalender

| Frequentie | Taak |
|---|---|
| Dagelijks | Back-up controleren; Gatus-dashboard bekijken |
| Wekelijks | Logs controleren; schijfruimte controleren |
| Maandelijks | Images/OS updaten volgens procedure; back-up offsite kopiëren |
| Per kwartaal | Restore testen; wachtwoorden en toegangsrechten herzien |
| Jaarlijks | TLS-certificaten en reverse proxy-configuratie controleren |
