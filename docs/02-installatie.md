# 02 – Installatie op een nieuwe Docker-host

Deze procedure beschrijft een volledige installatie op een schone Linux-host.
De stack is getest met Docker Engine 29.x en Docker Compose v5.x, maar werkt
met elke recente Docker Engine 24+ en Compose v2.20+.

## 1. Vereisten

| Item | Minimum | Aanbevolen |
|---|---|---|
| CPU | 2 cores | 4 cores |
| RAM | 2 GB | 4 GB |
| Schijf | 5 GB vrij | 20 GB vrij |
| OS | Linux x86_64/arm64 | Debian 12/13 of Ubuntu 22.04/24.04 |
| Docker | Engine 24+ | recentste stabiele versie |
| Compose | v2.20+ | recentste v2/v5 |
| Netwerk | poorten 8090, 8081, 8082, 8025 vrij | idem |

Docker Desktop op macOS/Windows werkt ook. De bash-scripts draaien dan in
WSL2 (Windows) of in de terminal (macOS).

## 2. Project ophalen

### Optie A – via git

```bash
git clone https://github.com/SimonHerbout/it-support-project.git
cd it-support-project
```

### Optie B – via een zip

```bash
unzip it-support-project.zip
cd it-support-project
```

### Optie C – naar een andere host kopiëren

```bash
# vanaf de bronhost
rsync -av --exclude .env --exclude backups ./it-support-project/ \
  user@doelhost:/opt/it-support-project/

# op de doelhost
cd /opt/it-support-project
```

Neem **nooit** de `.env` mee naar een andere host: die bevat de geheimen van
de bronomgeving. Laat `setup.sh` een nieuwe `.env` genereren.

## 3. Docker installeren (alle gangbare Linux-distributies)

Het script `scripts/install-docker.sh` detecteert je distributie en gebruikt de
bijbehorende pakketbeheerder. Het installeert de basispakketten (`git`, `curl`,
`openssl`, `iproute2`), Docker Engine en de Docker Compose-plugin, start de
Docker-daemon en voegt je gebruiker toe aan de `docker`-groep.

```bash
./scripts/install-docker.sh
```

| Distributie | Pakketbeheerder | Wat het script doet |
|---|---|---|
| Debian, Ubuntu, Raspberry Pi OS en afgeleiden | `apt-get` | Officiële Docker-repository toevoegen en `docker-ce` + `docker-compose-plugin` installeren; bij oudere afgeleiden terugvallen op `docker.io` + Compose-pakket |
| Fedora, RHEL, CentOS, Rocky Linux, AlmaLinux | `dnf` / `yum` | Officiële Docker-repository toevoegen en `docker-ce` + `docker-compose-plugin` installeren |
| Arch Linux, Manjaro, EndeavourOS | `pacman` | `docker` en `docker-compose` installeren |
| openSUSE, SLES | `zypper` | `docker` en `docker-compose` installeren |
| Alpine Linux | `apk` | `docker` en `docker-cli-compose` installeren |

> **Alpine:** installeer eerst `bash` (`sudo apk add bash`), want de overige
> scripts van het project gebruiken bash. Daarna werkt
> `./scripts/install-docker.sh` gewoon.

Wil je eerst zien wat het script gaat doen? Gebruik dan een dry-run:

```bash
./scripts/install-docker.sh --dry-run
```

Het script gebruikt `sudo` als je niet als root bent. Na de installatie sta je
in de `docker`-groep. Activeer die wijziging met `newgrp docker` of door
opnieuw in te loggen. Controleer daarna:

```bash
docker --version
docker compose version
docker run --rm alpine:3.21.10 echo "Docker werkt"
```

> De stack heeft **geen** root nodig. Alle commando's draaien als gewone
> gebruiker met toegang tot de Docker-socket. Op macOS/Windows gebruik je
> Docker Desktop en draai je de bash-scripts in WSL2 of een macOS-terminal.

## 4. Starten

```bash
./scripts/setup.sh
```

Het script doet het volgende:

1. controleert Docker, Compose en de daemon;
2. genereert `.env` met `openssl rand` (mode 600);
3. detecteert het eerste niet-loopback IPv4-adres via `hostname -I`;
4. valideert `compose.yaml` met `docker compose config -q`;
5. pullt de vijf vastgepinde images;
6. start de stack met `docker compose up -d --wait --wait-timeout 480`;
7. toont URL's, admincredentials en nuttige commando's.

De eerste start duurt doorgaans 2–5 minuten: osTicket installeert zichzelf en
BookStack voert databasemigraties uit.

### Eigen hostnaam of IP opgeven

```bash
PUBLIC_HOST=192.168.1.50 ./scripts/setup.sh
```

of achteraf:

```bash
sed -i 's/^PUBLIC_HOST=.*/PUBLIC_HOST=192.168.1.50/' .env
docker compose up -d
```

`PUBLIC_HOST` wordt gebruikt voor de absolute links in osTicket en BookStack.
Gebruik je een DNS-naam, dan moet die naam vanop de client naar de host
wijzen.

### Poorten wijzigen

Zet de gewenste poorten in `.env` en herstart:

```bash
TICKET_PORT=9090
WIKI_PORT=9081
STATUS_PORT=9082
MAILPIT_UI_PORT=9025
```

```bash
docker compose up -d
```

De URL's in de setup-output gebruiken automatisch de nieuwe poorten. Pas bij
een bestaande installatie ook `BOOKSTACK_APP_URL`/`OST_HELPDESK_URL` aan en
werk BookStack bij:

```bash
docker compose exec wiki php /app/www/artisan bookstack:update-url \
  http://oud:8081 http://nieuw:9081
```

## 5. Verifiëren

```bash
make ps
make test
```

Verwacht:

- vijf containers met status `running`;
- `db`, `ticketing`, `wiki` en `mailpit` met health `healthy`;
- alle smoke tests `PASS`;
- Gatus toont vier groene endpoints na ongeveer 30 seconden.

Open daarna:

- <http://HOST:8090> – osTicket
- <http://HOST:8081> – BookStack
- <http://HOST:8082> – Gatus
- <http://HOST:8025> – Mailpit

## 6. Firewall

Met `ufw` op Debian/Ubuntu:

```bash
sudo ufw allow 8090/tcp comment 'osTicket'
sudo ufw allow 8081/tcp comment 'BookStack'
sudo ufw allow 8082/tcp comment 'Gatus'
sudo ufw allow 8025/tcp comment 'Mailpit'
sudo ufw enable
sudo ufw status
```

Beperk de toegang tot het LAN wanneer de stack niet publiek mag zijn:

```bash
sudo ufw allow from 192.168.1.0/24 to any port 8090 proto tcp
```

Publiceer de database **nooit**: er is geen `ports`-mapping voor `db` en dat
hoort zo te blijven.

## 7. Reverse proxy met HTTPS (optioneel, aanbevolen)

Voor een demo op het LAN is HTTP voldoende. Wil je echte domeinen en TLS, zet
de stack achter Caddy, Traefik of nginx. Voorbeeld met Caddy op dezelfde host:

```caddyfile
support.example.com {
    reverse_proxy 127.0.0.1:8090
}

wiki.example.com {
    reverse_proxy 127.0.0.1:8081
}

status.example.com {
    reverse_proxy 127.0.0.1:8082
}
```

Pas daarna `.env` aan:

```bash
PUBLIC_HOST=support.example.com
BIND_ADDRESS=127.0.0.1
OST_HELPDESK_URL=https://support.example.com
BOOKSTACK_APP_URL=https://wiki.example.com
OST_TRUSTED_PROXIES=172.16.0.0/12
```

```bash
docker compose up -d
```

- `BIND_ADDRESS=127.0.0.1` zorgt dat alleen de proxy bij de containers kan.
- `OST_TRUSTED_PROXIES` laat osTicket het echte client-IP en HTTPS detecteren.
- BookStack moet na een URL-wijziging eenmalig
  `php artisan bookstack:update-url <oud> <nieuw>` krijgen.
- Caddy regelt automatisch Let's Encrypt-certificaten als poort 80/443
  bereikbaar zijn en de DNS klopt.

## 8. Op een andere Docker-host (zo weinig mogelijk handmatig werk)

1. Kopieer of clone de repo (stap 2), **zonder** `.env`.
2. Installeer Docker en Compose met `./scripts/install-docker.sh` (stap 3).
3. Voer `./scripts/setup.sh` uit (stap 4).
4. Klaar. De images worden gepullt, secrets gegenereerd, databases
   geïnitialiseerd en healthchecks afgewacht.

Er is geen manuele SQL-import, geen installer-wizard en geen configuratie van
BookStack of osTicket nodig. De enige omgevingsspecifieke waarde is
`PUBLIC_HOST`, dat automatisch wordt gedetecteerd.

## 9. Stoppen, verwijderen en opnieuw beginnen

```bash
# Stoppen, data bewaren
docker compose down

# Opnieuw starten
docker compose up -d --wait

# Alles verwijderen, inclusief volumes (onomkeerbaar)
./scripts/reset.sh
```

Een volledige schone herstart:

```bash
./scripts/reset.sh --yes
rm -f .env
./scripts/setup.sh
```

## 10. Installatieproblemen

Zie [`08-troubleshooting.md`](08-troubleshooting.md). De meest voorkomende
oorzaken zijn:

- poort al in gebruik (`ss -ltnp | grep 8090`);
- Docker-daemon niet bereikbaar (gebruiker niet in `docker`-groep);
- te weinig geheugen (BookStack/osTicket initialisatie);
- een oude `.env` met afwijkende wachtwoorden na het hergebruiken van een
  bestaand `db-data`-volume.
