# IT Support Stack

Een complete, zelfstandig op te starten IT-supportomgeving met **Docker Compose**.
De stack bestaat uit vijf containers: een ticketing systeem, een knowledge base,
een aparte database, een statusdashboard en een lokale mail catcher voor
e-mailalerts (bonus).

> **Opdracht:** Microservices / IT-supportoplossing met Docker Compose
>
> **Auteur:** Simon Herbout
>
> **Versie:** 1.0.1 (december 2026)

---

## Inhoud

- [Functionele vereisten](#functionele-vereisten)
- [Architectuur](#architectuur)
- [Snel starten](#snel-starten)
- [Toegang en credentials](#toegang-en-credentials)
- [Eerste configuratie](#eerste-configuratie)
- [E-mailalerts (bonus)](#e-mailalerts-bonus)
- [Beheercommando's](#beheercommando39s)
- [Back-up en herstel](#back-up-en-herstel)
- [Documentatie](#documentatie)
- [Demonstratievideo](#demonstratievideo)
- [Beveiliging](#beveiliging)
- [Licentie](#licentie)

---

## Functionele vereisten

| Vereiste | Implementatie | Container |
|---|---|---|
| Ticketing systeem | **osTicket 1.18.4** – tickets, agents, departementen, SLA's, bijlagen | `ticketing` |
| Wiki / knowledge base | **BookStack 26.09.3** – boeken, hoofdstukken, pagina's, bestanden, gebruikers en rollen | `wiki` |
| Aparte databasecontainer | **MariaDB 11.8.10** – aparte databases voor osTicket en BookStack | `db` |
| Status van services | **Gatus 5.38.0** – HTTP- en TCP-checks, uptimehistorie, dashboard | `status` |
| Bonus: e-mailalerts | **Gatus → Mailpit** – alertmail bij een falende service, lokaal te bekijken | `status` + `mailpit` |
| Documentatie | Deze README + `docs/` met informationele en procedurele documentatie | – |

Na het eenmalig installeren van Docker start de volledige omgeving met **één
commando** (`./scripts/setup.sh`). Er zijn geen handmatige
database-aanpassingen, SQL-imports of installatiewizards nodig.

---

## Architectuur

```mermaid
flowchart LR
    user([Gebruiker / agent])

    subgraph host[Docker host]
        subgraph net[it-support bridge network]
            ticket["ticketing<br/>osTicket :80"]
            wiki["wiki<br/>BookStack :80"]
            db[("db<br/>MariaDB :3306")]
            status["status<br/>Gatus :8080"]
            mail["mailpit<br/>SMTP :1025<br/>UI :8025"]
        end
    end

    user -->|":8090"| ticket
    user -->|":8081"| wiki
    user -->|":8082"| status
    user -->|":8025"| mail

    ticket -->|SQL| db
    wiki -->|SQL| db
    status -->|HTTP/TCP checks| ticket
    status -->|HTTP/TCP checks| wiki
    status -->|TCP check| db
    status -->|HTTP check| mail
    status -->|SMTP alert| mail
```

- Alleen de webpoorten worden gepubliceerd. **MariaDB is niet van buitenaf
  bereikbaar**; alle databasetoegang verloopt via het interne bridge-netwerk.
- Elke service heeft een eigen named volume voor persistente data.
- Gezondheidschecks bepalen de startvolgorde: de applicaties starten pas
  nadat MariaDB `healthy` is.
- Gatus controleert de andere containers elke 30 seconden en stuurt bij twee
  opeenvolgende fouten een e-mail naar Mailpit.

### Screenshots

| osTicket – gebruikersportaal | BookStack – knowledge base |
|---|---|
| ![osTicket](docs/images/01-osticket-home.jpeg) | ![BookStack](docs/images/05-bookstack-page.jpeg) |

| Gatus – statusdashboard | Mailpit – e-mailalert |
|---|---|
| ![Gatus](docs/images/06-gatus-dashboard.jpeg) | ![Mailpit](docs/images/08-mailpit-alert.jpeg) |

Meer schermafbeeldingen: [`docs/images/`](docs/images/).

Meer details: [`docs/01-architectuur.md`](docs/01-architectuur.md).

---

## Snel starten

### Vereisten

- Linux-host met **Docker Engine 24+** en **Docker Compose v2.20+**
  (Docker Desktop op macOS/Windows werkt ook)
- 2 GB RAM en 5 GB vrije schijfruimte
- Poorten `8090`, `8081`, `8082` en `8025` vrij
- `curl` en `openssl` (aanwezig op vrijwel elke Linux-distributie)

### Installeren en starten

```bash
git clone https://github.com/SimonHerbout/it-support-project.git
cd it-support-project
./scripts/install-docker.sh   # eenmalig: Docker + Compose voor jouw distro
./scripts/setup.sh            # .env genereren, images pullen en stack starten
```

`./scripts/install-docker.sh` detecteert je distributie en gebruikt de juiste
pakketbeheerder: `apt-get` (Debian/Ubuntu/Raspberry Pi OS), `dnf`/`yum`
(Fedora/RHEL/Rocky/AlmaLinux), `pacman` (Arch/Manjaro), `zypper` (openSUSE)
of `apk` (Alpine; installeer daar eerst `bash` met `sudo apk add bash`). Het
script installeert ook `git`, `curl`, `openssl` en `iproute2`, start de
Docker-daemon en voegt je gebruiker toe aan de `docker`-groep. Met
`./scripts/install-docker.sh --dry-run` toon je alleen de commando's. Heb je al
Docker en Compose? Dan sla je deze stap over. Na de groepswijziging mogelijk
even `newgrp docker` uitvoeren of opnieuw inloggen.

`./scripts/setup.sh` doet daarna het volgende:

1. controleert Docker en Compose;
2. genereert een `.env` met willekeurige wachtwoorden en een BookStack-sleutel;
3. detecteert het LAN-IP van de host voor correcte links;
4. pullt de vastgepinde images;
5. start alle containers en wacht tot ze gezond zijn;
6. drukt de URL's en de admincredentials af.

Wil je een specifiek adres gebruiken (LAN-IP, Tailscale-IP of DNS-naam), geef
dat dan mee:

```bash
PUBLIC_HOST=100.91.165.59 ./scripts/setup.sh
```

`PUBLIC_HOST` bepaalt de links die osTicket en BookStack genereren. Gebruik
hier **niet** `localhost` als je de stack vanaf een andere machine bezoekt.

> **Andere Docker-host?** Kopieer de map (of clone de repo), zorg dat Docker
> draait en voer opnieuw `./scripts/setup.sh` uit. De `.env` wordt lokaal
> gegenereerd en is nooit nodig op de nieuwe host. Zie
> [`docs/02-installatie.md`](docs/02-installatie.md) voor een volledige
> handleiding, inclusief firewall en reverse proxy.

### Handmatig starten (zonder script)

```bash
cp .env.example .env
# vervang alle CHANGE_ME-waarden door eigen geheimen
docker compose up -d --wait
```

---

## Toegang en credentials

Na `./scripts/setup.sh` (voorbeeldpoorten):

| Dienst | URL | Login |
|---|---|---|
| osTicket (tickets) | `http://HOST:8090` | admin-e-mail + wachtwoord uit `.env` |
| osTicket adminpaneel | `http://HOST:8090/scp/` | idem |
| BookStack (wiki) | `http://HOST:8081` | `admin@admin.com` / `password` (eerste login) |
| Gatus (status) | `http://HOST:8082` | geen login |
| Mailpit (inbox) | `http://HOST:8025` | geen login |

Vervang `HOST` door het IP of de DNS-naam van de machine waarop Docker draait.
Gebruik **niet** `localhost` als je browser op een andere machine draait: dan
verwijst `localhost` naar je eigen pc. In deze installatie is dat bijvoorbeeld
`100.91.165.59` (Tailscale) of `192.168.0.208` (LAN). Laat de actuele URL's
zien met:

```bash
make urls
# of
./scripts/urls.sh
```

De gegenereerde osTicket-credentials staan onderaan de output van
`./scripts/setup.sh` en in `.env`:

```bash
grep -E 'OST_ADMIN_EMAIL|OST_ADMIN_PASSWORD' .env
```

> `PUBLIC_HOST` in `.env` bepaalt de links die osTicket en BookStack genereren.
> Pas je die aan, herstart dan `wiki` en `ticketing` met
> `docker compose up -d wiki ticketing`.

---

## Eerste configuratie

1. **BookStack** – log in met `admin@admin.com` / `password` en wijzig
   onmiddellijk het wachtwoord via *Avatar → Edit profile*. Maak daarna een
   boek aan voor je knowledge base.
2. **osTicket** – log in op `/scp/` met de gegenereerde admincredentials.
   osTicket vraagt bij de eerste login om een nieuw wachtwoord; kies er een
   sterk wachtwoord en bewaar het veilig. Pas daarna de systeeminstellingen
   aan (naam helpdesk, e-mailadres) en maak eventueel extra
   agents/departementen aan.
3. **Gatus** – open het dashboard. De vier endpoints worden binnen 30 seconden
   groen.
4. **Mailpit** – hier verschijnen de alertmails van Gatus. Optioneel kan
   osTicket ook via Mailpit mailen (SMTP-host `mailpit`, poort `1025`).

Gedetailleerde procedures: [`docs/03-gebruik.md`](docs/03-gebruik.md).

---

## E-mailalerts (bonus)

Gatus verstuurt een e-mail wanneer een endpoint twee keer na elkaar faalt en
opnieuw wanneer het herstelt. Mailpit vangt die mails op, zodat de demo volledig
lokaal en zonder externe SMTP-server werkt.

Test het zelf:

```bash
./scripts/test-alert.sh
```

Het script stopt tijdelijk de ticketingcontainer, wacht tot Gatus rood wordt,
controleert of de alertmail in Mailpit staat en start de container daarna
automatisch opnieuw.

---

## Beheercommando's

```bash
make help       # overzicht van alle commando's
make ps         # status en health van de containers
make urls       # toon de URL's op basis van PUBLIC_HOST
make logs       # live logs
make test       # smoke tests (HTTP, database, Gatus, Mailpit)
make backup     # databases + uploads + config back-uppen
make down       # stoppen, data blijft bewaard
make reset      # stoppen en ALLE data verwijderen
```

Of rechtstreeks met Docker Compose:

```bash
docker compose ps
docker compose logs -f ticketing
docker compose restart wiki
docker compose down
```

---

## Back-up en herstel

```bash
./scripts/backup.sh
# -> backups/20261212T210000Z/...

./scripts/restore.sh backups/20261212T210000Z
```

De back-up bevat een consistente SQL-dump van beide databases en tar-archieven
van de BookStack-configuratie/uploads, osTicket-bijlagen, Gatus-historiek en
Mailpit-berichten. Details en een disaster-recovery-scenario staan in
[`docs/04-beheer-en-onderhoud.md`](docs/04-beheer-en-onderhoud.md).

---

## Documentatie

| Document | Inhoud |
|---|---|
| [`docs/01-architectuur.md`](docs/01-architectuur.md) | Componenten, netwerk, datastromen, ontwerpkeuzes |
| [`docs/02-installatie.md`](docs/02-installatie.md) | Installatie op een nieuwe Docker-host, firewall, reverse proxy |
| [`docs/03-gebruik.md`](docs/03-gebruik.md) | Tickets, wiki-artikels, bestanden, statusdashboard, mail |
| [`docs/04-beheer-en-onderhoud.md`](docs/04-beheer-en-onderhoud.md) | Updates, logs, back-up/restore, disaster recovery |
| [`docs/05-testplan.md`](docs/05-testplan.md) | Testgevallen en acceptatiecriteria |
| [`docs/06-demo-video.md`](docs/06-demo-video.md) | Draaiboek voor de demonstratievideo |
| [`docs/07-beveiliging.md`](docs/07-beveiliging.md) | Secrets, netwerkisolatie, TLS, GDPR |
| [`docs/08-troubleshooting.md`](docs/08-troubleshooting.md) | Veelvoorkomende problemen en oplossingen |
| [`docs/09-oplevering.md`](docs/09-oplevering.md) | Checklist voor de Leho-upload en de git-repo |
| [`docs/10-bronnen.md`](docs/10-bronnen.md) | Gebruikte documentatie en image-referenties |

---

## Demonstratievideo

De korte demonstratievideo toont de architectuur, de draaiende containers en de
belangrijkste functionaliteit: een ticket aanmaken en behandelen, een
wikipagina met bijlage, het statusdashboard, de alertmail in Mailpit en herstel
en persistentie.

[Bekijk de demonstratievideo (OneDrive)](https://studenthowest-my.sharepoint.com/personal/simon_herbout_student_howest_be/_layouts/15/stream.aspx?id=%2Fpersonal%2Fsimon%5Fherbout%5Fstudent%5Fhowest%5Fbe%2FDocuments%2FMicroServices%2FContainerized%20IT%20support%20oplossing%2Emp4&share=cQruKZrtjgc%2DSZ0sL1lmDfoVEgUDSt387SkKjh0j6mJsCFKBMQ&referrer=StreamWebApp%2EWeb&referrerScenario=AddressBarCopied%2Eview%2E8211bd61%2Dd6a2%2D4f1e%2D9a25%2D8457ebf9b8b6)

Het draaiboek van de opname staat in
[`docs/06-demo-video.md`](docs/06-demo-video.md).

---

## Beveiliging

- Geen wachtwoorden in git: `.env` staat in `.gitignore` en wordt met mode
  `600` aangemaakt.
- Databasepoort niet gepubliceerd; alleen het interne netwerk heeft toegang.
- Images zijn vastgepind op expliciete versies voor reproduceerbare builds.
- `no-new-privileges` op alle containers, json-file logging met rotatie.
- Voor productiegebruik: TLS via een reverse proxy, Docker secrets of een
  secrets manager, regelmatige updates en versleutelde back-ups. Zie
  [`docs/07-beveiliging.md`](docs/07-beveiliging.md).

Dit is een educatieve opstelling. Wijzig de standaard BookStack-login
onmiddellijk en plaats de stack niet rechtstreeks op het publieke internet
zonder TLS en toegangsbeheer.

---

## Licentie

[MIT](LICENSE) © 2026 Simon Herbout
