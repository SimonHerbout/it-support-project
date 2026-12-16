# 05 – Testplan en acceptatie

## 1. Testomgeving

| Item | Waarde |
|---|---|
| Host | Linux (Raspberry Pi / ARM64) |
| Docker Engine | 29.9.2 |
| Docker Compose | v5.6.1 |
| Projectversie | 1.0.1 |
| Uitgevoerd op | 12 december 2026 (aanvullend op 15 december 2026) |
| Uitvoerder | Simon Herbout |

De testen zijn herhaalbaar. Voer ze uit met:

```bash
./scripts/smoke-test.sh
./scripts/test-alert.sh
```

## 2. Acceptatiecriteria

De opdracht is geslaagd wanneer:

- [x] minstens drie containers actief zijn;
- [x] een ticketing systeem werkt;
- [x] een wiki/knowledge base werkt, inclusief bestanden;
- [x] een aparte databasecontainer aanwezig is;
- [x] een statuscontainer de services toont;
- [x] de stack met één commando op een andere Docker-host start;
- [x] een README en informationele/procedurele documentatie aanwezig zijn;
- [x] e-mailalerts als bonus werken;
- [x] een demonstratievideo is opgenomen en gedeeld (link in
  [`README.md`](../README.md#demonstratievideo) en
  [`09-oplevering.md`](09-oplevering.md#4-video); draaiboek in
  [`06-demo-video.md`](06-demo-video.md)).

## 3. Testgevallen

| ID | Scenario | Stappen | Verwacht resultaat | Resultaat |
|---|---|---|---|---|
| T01 | Compose-configuratie geldig | `docker compose config -q` | Geen fouten | **PASS** |
| T02 | Koude start | `./scripts/setup.sh` op lege volumes | 5 containers draaien | **PASS** |
| T03 | Healthchecks | `make ps` | db/ticketing/wiki/mailpit healthy | **PASS** |
| T04 | Database niet publiek | `ss -ltnp \| grep 3306` en `docker compose ps` | MariaDB heeft geen hostpoort | **PASS** |
| T05 | osTicket bereikbaar | `curl -I http://127.0.0.1:8090/` | HTTP 200 | **PASS** |
| T06 | Ticket aanmaken | Ticket via gebruikersportaal, daarna bekijken in `/scp/` | Ticket zichtbaar bij agent | **PASS** |
| T07 | Ticket beantwoorden | Agent post reply, status wijzigen | Reply zichtbaar, status gewijzigd | **PASS** |
| T08 | Wiki bereikbaar | `curl http://127.0.0.1:8081/status` | HTTP 200, `database:true` | **PASS** |
| T09 | Wiki-pagina + bestand | Boek/pagina maken, PDF uploaden | Pagina en bijlage downloadbaar | **PASS** |
| T10 | Statusdashboard | Open Gatus | 4 endpoints, allemaal groen | **PASS** |
| T11 | Storing + alert | `./scripts/test-alert.sh` | osTicket rood, mail in Mailpit | **PASS** |
| T12 | Herstel na storing | `docker compose start ticketing` | Gatus weer groen | **PASS** |
| T13 | Persistentie | `docker compose restart`, daarna data controleren | Ticket, wiki en uploads blijven | **PASS** |
| T14 | Back-up | `./scripts/backup.sh` | SQL-dump + 4 volume-archieven | **PASS** |
| T15 | Restore | `./scripts/restore.sh <backup>` | Data terug, smoke tests groen | **PASS** |
| T16 | Secrets niet in git | `git ls-files \| grep .env` | Alleen `.env.example` | **PASS** |
| T17 | Herstart-bestendig | `docker compose restart` + `docker compose up -d --wait` | Containers en data komen terug | **PASS** |
| T18 | CI-validatie | GitHub Actions workflow | Groen | **PASS** (run [49583464613](https://github.com/SimonHerbout/it-support-project/actions/runs/49583464613)) |
| T19 | Installatiescript | `./scripts/install-docker.sh --dry-run` voor Debian, Linux Mint, Kali, Fedora, Rocky, Arch, openSUSE en Alpine | Juiste pakketbeheerder en commando's, geen wijzigingen | **PASS** (15 december 2026) |

> Een volledige hostreboot is niet uitgevoerd op de testhost. Alle containers
> hebben `restart: unless-stopped`, dus ze komen na een reboot automatisch
> terug. Test dit op de definitieve demo-host met `sudo reboot`.

> Op 15 december 2026 zijn na toevoeging van `scripts/install-docker.sh` de
> smoke tests (15 geslaagd, 0 mislukt), ShellCheck en `docker compose config -q`
> opnieuw uitgevoerd en geslaagd.

## 4. Bewijsmateriaal

De onderstaande schermafbeeldingen zijn gemaakt tijdens de testuitvoering op
12 december 2026.

| Bestand | Wat het aantoont |
|---|---|
| [`images/01-osticket-home.jpeg`](images/01-osticket-home.jpeg) | osTicket-gebruikersportaal bereikbaar |
| [`images/02-bookstack-login.jpeg`](images/02-bookstack-login.jpeg) | BookStack-loginpagina |
| [`images/03-osticket-agent-tickets.jpeg`](images/03-osticket-agent-tickets.jpeg) | Agent ziet het aangemaakte ticket in de wachtrij |
| [`images/04-osticket-ticket-detail.jpeg`](images/04-osticket-ticket-detail.jpeg) | Ticket met reply en status *Resolved* |
| [`images/05-bookstack-page.jpeg`](images/05-bookstack-page.jpeg) | Wikipagina met bijlage `printer-handleiding.txt` |
| [`images/06-gatus-dashboard.jpeg`](images/06-gatus-dashboard.jpeg) | Gatus: 4 endpoints groen |
| [`images/07-mailpit-inbox.jpeg`](images/07-mailpit-inbox.jpeg) | Mailpit met alert- en resolved-mail |
| [`images/08-mailpit-alert.jpeg`](images/08-mailpit-alert.jpeg) | Detail van de *Alert triggered*-mail |

Aanvullend bewijs staat in de terminaloutput van:

- `scripts/smoke-test.sh` → **15 geslaagd, 0 mislukt**;
- `scripts/test-alert.sh` → alertmail ontvangen en herstel bevestigd;
- `scripts/backup.sh` → SQL-dump + 4 volume-archieven;
- `scripts/restore.sh` → data en smoke tests na restore groen.

## 5. Functionele test – ticketflow

1. Open <http://HOST:8090>.
2. Maak een ticket aan met onderwerp *Printer werkt niet* en een tekstbijlage.
3. Open <http://HOST:8090/scp/> en log in.
4. Open het ticket, post een reply en zet de status op *Resolved*.
5. Open het ticket opnieuw in het gebruikersportaal.
6. **Verwacht:** de reply en de status zijn zichtbaar; de bijlage is
   downloadbaar.

## 6. Functionele test – wikiflow

1. Open <http://HOST:8081> en log in.
2. Maak een boek *IT Support Knowledge Base*.
3. Maak een pagina *Printer werkt niet - stappenplan* met een tekstbijlage.
4. Log uit en log in als een viewer (of gebruik een incognitovenster).
5. **Verwacht:** de pagina is leesbaar en de bijlage is downloadbaar.

## 7. Functionele test – status en alerting

1. Open <http://HOST:8082>. Alle endpoints zijn groen.
2. Voer `docker compose stop ticketing` uit.
3. Wacht 60–90 seconden.
4. **Verwacht:** osTicket wordt rood; in Mailpit staat een mail met onderwerp
   *osTicket (ticketing): Alert triggered*.
5. Voer `docker compose start ticketing` uit.
6. Wacht tot Gatus twee successen heeft geregistreerd.
7. **Verwacht:** osTicket is groen; er verschijnt een *Alert resolved*-mail.

## 8. Niet-functionele controles

| Controle | Commando | Criterium |
|---|---|---|
| Responstijd dashboard | `curl -w '%{time_total}'` | < 1 s lokaal |
| Resourcegebruik | `docker stats --no-stream` | Past binnen 2 GB RAM |
| Logrotatie | `docker inspect` | max-size 10m, max-file 3 |
| Herstartbeleid | `docker inspect` | `unless-stopped` |
| DB-isolatie | `docker compose port db 3306` | geen publicatie |
| Bestandsrechten | `stat -c '%a' .env` | 600 |

## 9. Bekende beperkingen van de tests

- De alerttest duurt ongeveer 1–3 minuten omdat Gatus een interval van 30
  seconden en een failure-threshold van 2 gebruikt.
- Een echte reboottest is hostafhankelijk; voer die uit op de definitieve
  demo-host.
- De restoretest vervangt alle data. Maak eerst een extra back-up van de
  demo-data als je die wil bewaren.
- TLS en reverse proxy zijn niet standaard getest; dat is optionele
  productie-uitbreiding.
