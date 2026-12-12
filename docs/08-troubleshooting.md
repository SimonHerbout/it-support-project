# 08 – Troubleshooting

## 1. Eerst kijken

```bash
make ps
docker compose ps
docker compose logs --tail=100
docker compose config
```

Veel problemen zijn zichtbaar in de healthstatus of de laatste logregels.

## 2. Veelvoorkomende problemen

### Poort is al in gebruik

**Symptoom:** `Bind for 0.0.0.0:8090 failed: port is already allocated`.

```bash
ss -ltnp | grep -E '8090|8081|8082|8025'
```

Stop het andere proces of wijzig de poort in `.env` en herstart:

```bash
docker compose up -d
```

### Docker-daemon niet bereikbaar

**Symptoom:** `Cannot connect to the Docker daemon`.

```bash
sudo systemctl status docker
sudo usermod -aG docker "$USER"
newgrp docker
```

### Container blijft `unhealthy`

```bash
docker inspect --format '{{json .State.Health}}' itsupport-wiki | jq
docker compose logs --tail=200 wiki
```

Mogelijke oorzaken:

| Container | Oorzaak | Oplossing |
|---|---|---|
| `db` | Eerste initialisatie duurt lang | Wacht 1–2 minuten; controleer `docker compose logs db` |
| `ticketing` | Database nog niet klaar of verkeerde DB-gegevens | `docker compose logs ticketing`; controleer `.env` |
| `wiki` | BookStack-migraties duren lang of DB-fout | `docker compose logs wiki`; controleer `bookstack`-database |
| `mailpit` | Poort/volume-probleem | `docker compose logs mailpit` |

### BookStack geeft HTTP 500

1. `docker compose logs --tail=200 wiki`
2. Controleer of de database gezond is:

   ```bash
   docker compose exec db mariadb -uroot -p"$(grep '^DB_ROOT_PASSWORD=' .env | cut -d= -f2-)" \
     -e 'SHOW DATABASES; SELECT 1;'
   ```

3. Controleer of `APP_KEY` correct is (moet met `base64:` beginnen en 32 bytes
   bevatten).
4. Herstart: `docker compose restart wiki`.

### BookStack-login werkt niet

- Standaardlogin is `admin@admin.com` / `password` bij een **nieuwe** database.
- Is het wachtwoord al gewijzigd? Gebruik het nieuwe wachtwoord.
- Bij een bestaand `bookstack-config`-volume en een nieuwe database kan de
  oude config niet meer kloppen. Herstel de back-up of reset de stack.

### osTicket-installatie blijft hangen

- De eerste installatie kan 1–3 minuten duren.
- Controleer of `OST_SECRET_SALT` exact 32 tekens is.
- Controleer of de database gebruiker rechten heeft op `osticket`:

  ```bash
  docker compose exec db mariadb -uroot -p"$(grep '^DB_ROOT_PASSWORD=' .env | cut -d= -f2-)" \
    -e "SHOW GRANTS FOR 'osticket'@'%';"
  ```

- Bekijk `docker compose logs ticketing`.

### osTicket toont verkeerde links of redirect naar localhost

- `PUBLIC_HOST` of `OST_HELPDESK_URL` is fout.
- Pas `.env` aan en herstart:

  ```bash
  sed -i 's/^PUBLIC_HOST=.*/PUBLIC_HOST=192.168.1.50/' .env
  docker compose up -d
  ```

- Voor een reverse proxy: stel `OST_HELPDESK_URL` in op de publieke URL en
  `OST_TRUSTED_PROXIES` op het proxynetwerk.

### BookStack-links verwijzen naar de oude URL

```bash
docker compose exec wiki php /app/www/artisan bookstack:update-url \
  http://oud:8081 http://nieuw:8081
```

### Gatus toont geen endpoints of een configuratiefout

```bash
docker compose logs status
docker compose exec status /gatus --help 2>&1 | head
```

- Controleer de YAML-indentatie in `config/gatus/config.yaml`.
- Gatus heeft geen shell; gebruik `docker compose logs`.
- Na een configwijziging: `docker compose restart status`.
- Test de API:

  ```bash
  curl -s http://127.0.0.1:8082/api/v1/endpoints/statuses | head
  ```

### Geen alertmail in Mailpit

- Gatus alert na 2 opeenvolgende fouten; wacht minstens 60–90 seconden.
- Controleer de Gatus-logs op SMTP-fouten.
- Controleer of Mailpit draait en gezond is.
- Test SMTP handmatig:

  ```bash
  docker compose exec mailpit /mailpit --help 2>&1 | head
  ```

- Controleer de mailbox via de API:

  ```bash
  curl -s http://127.0.0.1:8025/api/v1/messages
  ```

### Databasevolume bevat oude gegevens

De `MARIADB_*`-variabelen werken alleen bij de eerste initialisatie. Bij
hergebruik van een oud volume blijven oude wachtwoorden en databases bestaan.

- Voor een schone start: `./scripts/reset.sh --yes` (verwijdert alle data).
- Voor behoud van data: pas de wachtwoorden in MariaDB aan (zie
  `docs/04-beheer-en-onderhoud.md`).

### BookStack-volume heeft verkeerde rechten

LinuxServer gebruikt `PUID`/`PGID`. Controleer:

```bash
id
grep -E '^PUID|^PGID' .env
docker compose exec wiki id
```

Pas `PUID`/`PGID` aan op de eigenaar van de bestanden en herstart. Bij twijfel
kunnen de volumes gereset worden (dataverlies).

### Te weinig geheugen

**Symptoom:** containers worden herstart of de kernel OOM-killer grijpt in.

```bash
free -h
docker stats --no-stream
dmesg | tail -50
```

- Geef de host minstens 2 GB RAM (4 GB aanbevolen).
- Stop ongebruikte containers.
- Voeg eventueel geheugenlimieten toe in `compose.yaml`.

### Tijdzone verkeerd

`TZ=Europe/Brussels` staat in `.env`. Pas aan en herstart de betrokken
containers. BookStack en osTicket nemen de tijdzone over bij het starten.

### Container start niet na een configwijziging

```bash
docker compose config
docker compose up -d
docker compose logs --tail=100 <service>
```

`docker compose config` toont de volledig geïnterpoleerde configuratie en
maakt fouten in `.env` of YAML snel zichtbaar.

## 3. Volledige reset

```bash
./scripts/reset.sh --yes
rm -f .env
./scripts/setup.sh
```

Dit verwijdert **alle** data. Maak eerst een back-up als je iets wil bewaren.

## 4. Hulp nodig?

- README en `docs/`
- `docker compose logs`
- officiële documentatie in [`10-bronnen.md`](10-bronnen.md)
- GitHub Issues van de gebruikte images
