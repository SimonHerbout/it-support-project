# Changelog

Alle noemenswaardige wijzigingen aan dit project.

Het formaat is gebaseerd op [Keep a Changelog](https://keepachangelog.com/nl/1.1.0/)
en het project gebruikt [Semantic Versioning](https://semver.org/lang/nl/).

## [1.0.1] – 2026-12-15

### Toegevoegd

- `scripts/install-docker.sh`: installeert Docker Engine, Compose v2 en de
  basispakketten via `apt-get`, `dnf`/`yum`, `pacman`, `zypper` of `apk`;
  ondersteunt `--dry-run`.
- `make install-docker`.

### Gewijzigd

- README-versie en formulering over de start met één commando bijgewerkt.
- Testplan aangevuld met de installer-test en de actuele groene CI-run.
- Opleveringsinstructies verduidelijkt: het Word-verslag is gitignored en moet
  expliciet aan de Leho-zip worden toegevoegd.
- `compose.yaml` en `scripts/urls.sh` gebruiken geen stille `localhost`-fallback
  meer voor `PUBLIC_HOST`; ontbreekt die waarde, dan volgt een duidelijke fout.

## [1.0.0] – 2026-12-12

### Toegevoegd

- Docker Compose-stack met vijf services:
  - osTicket 1.18.4 (ticketing)
  - BookStack 26.09.3 (knowledge base)
  - MariaDB 11.8.10 (aparte database)
  - Gatus 5.38.0 (statusdashboard)
  - Mailpit 1.34.1 (bonus: e-mailalerts)
- Automatische initialisatie van de BookStack-database.
- Healthchecks, startvolgorde en `restart: unless-stopped`.
- Named volumes voor alle persistente data.
- `.env`-generatie met willekeurige secrets en hostdetectie.
- Smoke tests, alerttest, back-up- en restore-scripts.
- README met informationele en procedurele documentatie.
- Documentatie voor architectuur, installatie, gebruik, beheer, testen,
  demo, beveiliging, troubleshooting, oplevering en bronnen.
- GitHub Actions-workflow voor Compose-validatie en ShellCheck.
- MIT-licentie.

### Beveiliging

- Databasepoort niet gepubliceerd.
- `.env` buiten git en met mode 600.
- `no-new-privileges` op alle containers.
- Images vastgepind op exacte versies.
- Logrotatie per container.

### Bekend

- Geen ingebouwde TLS; gebruik een reverse proxy voor productie.
- Geen MFA/SSO.
- Mailpit is een test-SMTP-server, geen productiemailserver.
