# 10 – Bronnen

## Gebruikte images en documentatie

| Component | Image | Documentatie |
|---|---|---|
| osTicket | `rinkp/osticket-dockerized:1.18.4` | <https://github.com/rinkp/osticket-dockerized> · <https://docs.osticket.com/> |
| BookStack | `lscr.io/linuxserver/bookstack:26.09.3` | <https://docs.linuxserver.io/images/docker-bookstack/> · <https://www.bookstackapp.com/docs/> |
| MariaDB | `mariadb:11.8.10` | <https://mariadb.com/kb/en/documentation/> · <https://hub.docker.com/_/mariadb> |
| Gatus | `ghcr.io/twin/gatus:v5.38.0` | <https://github.com/TwiN/gatus> |
| Mailpit | `axllent/mailpit:v1.34.1` | <https://mailpit.axllent.org/docs/> |
| Alpine (back-uphelper) | `alpine:3.21.10` | <https://hub.docker.com/_/alpine> |

## Docker

- Docker Compose file reference: <https://docs.docker.com/compose/compose-file/>
- Compose CLI: <https://docs.docker.com/compose/reference/>
- Docker volumes: <https://docs.docker.com/storage/volumes/>
- Healthchecks: <https://docs.docker.com/engine/reference/builder/#healthcheck>
- Docker installeren per distributie: <https://docs.docker.com/engine/install/>
- Installatiescript van het project: `scripts/install-docker.sh`
- `no-new-privileges`: <https://docs.docker.com/engine/reference/run/#security-configuration>

## Aanbevolen lectuur

- The Twelve-Factor App: <https://12factor.net/>
- OWASP Docker Security Cheat Sheet:
  <https://cheatsheetseries.owasp.org/cheatsheets/Docker_Security_Cheat_Sheet.html>
- OWASP Top 10: <https://owasp.org/www-project-top-ten/>
- GDPR / AVG (België): <https://www.gegevensbeschermingsautoriteit.be/>

## Versiebeleid

De images zijn vastgepind op de versies die tijdens de ontwikkeling en tests
zijn gebruikt:

```text
osTicket     1.18.4
BookStack    26.09.3
MariaDB      11.8.10
Gatus        5.38.0
Mailpit      1.34.1
Alpine       3.21.10
```

Controleer bij een update altijd de release notes en maak eerst een back-up.
Zie `docs/04-beheer-en-onderhoud.md`.
