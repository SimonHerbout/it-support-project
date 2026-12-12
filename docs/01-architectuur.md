# 01 – Architectuur

## 1. Doel en scope

Deze stack levert een volledige, demonstreerbare IT-supportomgeving:

- gebruikers kunnen **tickets** aanmaken en opvolgen;
- medewerkers delen **kennis en bestanden** via een wiki;
- alle gegevens staan in een **aparte databasecontainer**;
- een **statusdashboard** toont de gezondheid van de services;
- **e-mailalerts** (bonus) worden lokaal opgevangen en getoond.

De omgeving is ontworpen om met zo weinig mogelijk handmatige stappen op een
andere Docker-host te draaien. Eén bootstrap-script genereert de secrets,
detecteert het hostadres en start de volledige stack.

## 2. Componenten

| Service | Image (vastgepind) | Rol | Interne poort | Gepubliceerde poort |
|---|---|---|---|---|
| `ticketing` | `rinkp/osticket-dockerized:1.18.4` | osTicket helpdesk/ticketing | 80 | `TICKET_PORT` (8090) |
| `wiki` | `lscr.io/linuxserver/bookstack:26.09.3` | BookStack knowledge base | 80 | `WIKI_PORT` (8081) |
| `db` | `mariadb:11.8.10` | MariaDB, databases `osticket` en `bookstack` | 3306 | **niet gepubliceerd** |
| `status` | `ghcr.io/twin/gatus:v5.38.0` | Gatus statusdashboard en alerting | 8080 | `STATUS_PORT` (8082) |
| `mailpit` | `axllent/mailpit:v1.34.1` | SMTP-sink en webinbox (bonus) | 1025 / 8025 | `MAILPIT_UI_PORT` (8025) |

### Waarom deze tools?

- **osTicket** is een volwaardig, gratis ticketing systeem met agents,
  departementen, SLA's, bijlagen en een gebruikersportaal. De gekozen image
  automatiseert de installer volledig via omgevingsvariabelen.
- **BookStack** is een gebruiksvriendelijke wiki met een duidelijke hiërarchie
  (boeken → hoofdstukken → pagina's), bestandsuploads en fijnmazige
  rechten. De LinuxServer-image is goed gedocumenteerd en wordt actief
  onderhouden.
- **MariaDB** is een bewezen relationele database en wordt door beide
  applicaties ondersteund.
- **Gatus** is lichtgewicht, configureerbaar via YAML en ondersteunt HTTP-
  en TCP-checks, uptimehistorie en e-mailalerts.
- **Mailpit** maakt de bonusfunctionality volledig zelfstandig: er is geen
  externe SMTP-server of internetverbinding nodig.

## 3. Netwerkarchitectuur

```mermaid
flowchart TB
    internet["Gebruiker / browser"]

    subgraph dockerhost["Docker host"]
        direction TB
        ports["Gepubliceerde poorten<br/>8090 · 8081 · 8082 · 8025"]
        subgraph bridge["bridge network: it-support_support-net"]
            ticket["ticketing<br/>osTicket"]
            wiki["wiki<br/>BookStack"]
            db[("db<br/>MariaDB")]
            status["status<br/>Gatus"]
            mail["mailpit"]
        end
    end

    internet --> ports
    ports --> ticket
    ports --> wiki
    ports --> status
    ports --> mail
    ticket --> db
    wiki --> db
    status --> ticket
    status --> wiki
    status --> db
    status --> mail
```

- Alle services zitten op één user-defined bridge-netwerk. Daardoor kunnen ze
  elkaar op **servicenaam** bereiken (`db`, `ticketing`, ...) en is er geen
  DNS-configuratie nodig.
- Alleen HTTP(S)-poorten en de Mailpit-UI worden gepubliceerd. De database
  heeft **geen** `ports`-mapping en is dus niet vanaf de host of het LAN
  bereikbaar.
- De SMTP-poort van Mailpit (1025) is alleen intern beschikbaar. osTicket en
  Gatus kunnen er wel bij.
- `BIND_ADDRESS` kan op `127.0.0.1` worden gezet wanneer een reverse proxy op
  dezelfde host alles naar buiten doet.

## 4. Startvolgorde en gezondheid

```mermaid
sequenceDiagram
    participant C as docker compose
    participant DB as db (MariaDB)
    participant T as ticketing
    participant W as wiki
    participant S as status
    participant M as mailpit

    C->>DB: start
    DB-->>C: healthcheck: healthy
    C->>T: start (na healthy DB)
    C->>W: start (na healthy DB)
    C->>M: start
    C->>S: start
    T-->>C: / → HTTP 200
    W-->>C: /status → database=true
    S->>T: HTTP check elke 30s
    S->>W: HTTP check elke 30s
    S->>DB: TCP check elke 30s
    S->>M: HTTP check elke 30s
```

- `db` heeft een healthcheck op `healthcheck.sh --connect --innodb_initialized`.
- `ticketing` en `wiki` starten pas met `depends_on: condition: service_healthy`.
- `ticketing` controleert `http://localhost/`, `wiki` controleert
  `http://localhost/status` (inclusief database- en cacheconnectie).
- `--wait` in `setup.sh` en `make up` wacht tot alle healthchecks slagen.

## 5. Persistentie

| Volume | Gekoppeld aan | Inhoud |
|---|---|---|
| `db-data` | `/var/lib/mysql` | Beide databases |
| `osticket-attachments` | `/var/www/attachments` | Ticketbijlagen |
| `bookstack-config` | `/config` | BookStack-config, uploads, avatars |
| `gatus-data` | `/data` | SQLite-uptimehistorie |
| `mailpit-data` | `/data` | Opgevangen e-mails |

Named volumes overleven `docker compose down`. Alleen `docker compose down -v`
of `make reset` verwijdert ze. Back-ups worden gemaakt met
`scripts/backup.sh` (SQL-dump + tar-archieven).

## 6. Databases en initialisatie

MariaDB maakt bij de **eerste** initialisatie automatisch:

- database `osticket` + gebruiker `osticket` (via `MARIADB_*`);
- database `bookstack` + gebruiker `bookstack` via
  `config/mariadb/init-bookstack.sh`.

Het init-script draait alleen bij een lege datadir. Bij een bestaand
`db-data`-volume worden bestaande databases en wachtwoorden niet overschreven.
Daarom moet je bij het wijzigen van databasewachtwoorden ook het wachtwoord
in MariaDB zelf aanpassen (zie `docs/04-beheer-en-onderhoud.md`).

## 7. Monitoring en alerting

Gatus controleert:

| Endpoint | Type | Conditie |
|---|---|---|
| osTicket | HTTP | status 200 |
| BookStack | HTTP | status 200 + `database=true` + `cache=true` |
| MariaDB | TCP | verbinding mogelijk |
| Mailpit | HTTP | status 200 |

- Interval: 30 seconden.
- Alert na 2 opeenvolgende fouten; herstelmail na 2 successen.
- Alerttransport: SMTP naar `mailpit:1025`, afzender
  `gatus@itsupport.local`, ontvanger `support@itsupport.local`.
- Historiek: SQLite in `/data/gatus.db`.

Een fictief extern endpoint staat als commented voorbeeld in
`config/gatus/config.yaml`. Zo kan de statuspagina ook diensten tonen die niet
in de stack zitten.

## 8. Ontwerpkeuzes en best practices

| Best practice | Toepassing |
|---|---|
| Reproduceerbaar | Images vastgepind op exacte versies; geen `latest` |
| Infrastructure as Code | Volledige stack in `compose.yaml`, config in git |
| Secrets niet in git | `.env` gegenereerd, mode 600, in `.gitignore` |
| Least privilege | DB niet gepubliceerd, alleen interne netwerken, `no-new-privileges` |
| Healthchecks | Elke applicatie en de database hebben een healthcheck |
| Fail fast | `depends_on` met `service_healthy`, `--wait` bij startup |
| Data persistent | Named volumes voor alle state |
| Logging | json-file met rotatie (10 MB × 3 per container) |
| Herstelbaar | SQL-dump + volume-back-ups en een getest restore-script |
| Documentatie | README + informationele en procedurele docs |
| Automatisering | Bootstrap-, test-, backup- en alert-demo-scripts |
| CI | Compose-validatie en ShellCheck via GitHub Actions |

## 9. Beperkingen en uitbreidingen

- Geen ingebouwde TLS. Voor productie hoort een reverse proxy (Caddy, Traefik,
  nginx) met HTTPS vóór de stack. Zie `docs/02-installatie.md`.
- Geen SSO/MFA. osTicket en BookStack hebben eigen gebruikersbeheer.
- Geen centrale logging/metrics. Uitbreiding mogelijk met Prometheus, Grafana
  en Loki.
- Geen hoge beschikbaarheid: één Docker-host is een single point of failure.
  Back-ups en een gedocumenteerd restore-proces beperken het risico.
- De alertmail wordt lokaal opgevangen. Voor echte meldingen kan de
  Gatus-configuratie naar een externe SMTP-server of webhook worden uitgebreid.
