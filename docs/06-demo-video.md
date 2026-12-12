# 06 – Draaiboek voor de demonstratievideo

## 1. Voorbereiding

- [ ] Docker-host bereikbaar; `make ps` toont alles healthy.
- [ ] osTicket heeft een testticket en/of je maakt er live een aan.
- [ ] BookStack heeft een boek en pagina (of je maakt ze live aan).
- [ ] Gatus toont vier groene endpoints.
- [ ] Mailpit-inbox is leeg (handig voor de alertdemo).
- [ ] Browserzoom 100–125 %, terminalfont groot genoeg.
- [ ] `.env` staat niet open op het scherm; credentials zijn geblurd of
      vooraf ingevuld.
- [ ] Schermopname 1080p, microfoon getest.
- [ ] Tabbladen vooraf open:
      1. README / architectuurdiagram
      2. osTicket gebruikersportaal
      3. osTicket agentpaneel
      4. BookStack
      5. Gatus
      6. Mailpit
      7. terminal

## 2. Gewenste lengte

5–8 minuten. De opdracht vraagt een **korte** video; focus op de
functionaliteit en de infrastructuur, niet op elke instelling.

## 3. Draaiboek

### 0:00 – 0:30 | Introductie

**Beeld:** camera of titelkaart met naam, vak en opdracht.

**Vertel:**

> "Dit is mijn IT-supportoplossing met Docker Compose. De stack bestaat uit
> vijf containers: osTicket voor tickets, BookStack als knowledge base,
> MariaDB als aparte database, Gatus voor de status en Mailpit voor
> e-mailalerts. Ik toon eerst de architectuur en start daarna de omgeving."

### 0:30 – 1:15 | Architectuur

**Beeld:** `docs/01-architectuur.md`, Mermaid-diagram of een voorbereide
afbeelding.

**Vertel:**

- vijf services, één bridge-netwerk;
- alleen webpoorten gepubliceerd, database niet;
- named volumes voor persistente data;
- healthchecks en startvolgorde;
- Gatus controleert de andere containers en mailt via Mailpit.

**Toon kort:** `compose.yaml` (services, images, healthchecks, volumes).

### 1:15 – 2:00 | Opstarten en status

**Terminal:**

```bash
cd it-support-project
make ps
./scripts/smoke-test.sh
```

**Vertel:**

> "De volledige omgeving start met één script. Het genereert de secrets,
> detecteert het host-IP, pullt de vastgepinde images en wacht tot alle
> healthchecks slagen. De smoke test controleert de database, beide
> applicaties, Gatus en Mailpit."

**Toon:** de PASS-regels en de vijf containers.

### 2:00 – 3:15 | osTicket – ticket aanmaken

**Browser:** <http://HOST:8090>.

1. Klik **Open a New Ticket**.
2. Vul naam, e-mail, onderwerp *Printer werkt niet*.
3. Voeg een PDF of screenshot toe.
4. Klik **Create Ticket**.
5. Toon het ticketnummer.

**Vertel:**

> "Een eindgebruiker kan zonder account een ticket aanmaken en een bijlage
> toevoegen. De bijlage wordt in een Docker-volume bewaard."

### 3:15 – 4:15 | osTicket – agent behandelt het ticket

**Browser:** <http://HOST:8090/scp/>.

1. Log in (credentials vooraf invullen).
2. Open het nieuwe ticket.
3. Post een **Reply**.
4. Zet de status op **Resolved**.
5. Toon het resultaat in het gebruikersportaal.

**Vertel:**

> "De agent ziet het ticket in het agentpaneel, kan antwoorden, een interne
> notitie plaatsen, bijlagen toevoegen en de status wijzigen. Alle data staat
> in MariaDB."

### 4:15 – 5:15 | BookStack – knowledge base en bestand

**Browser:** <http://HOST:8081>.

1. Log in.
2. Open het boek *IT Support Knowledge Base*.
3. Maak een pagina *Printer werkt niet*.
4. Voeg een afbeelding en een PDF-bijlage toe.
5. Sla op en toon de pagina.
6. Toon eventueel **Settings → Users/Roles**.

**Vertel:**

> "BookStack is de knowledge base. Medewerkers maken boeken, hoofdstukken en
> pagina's, delen bestanden en beheren rechten via rollen. Zo staat de
> oplossing van het ticket centraal gedocumenteerd."

### 5:15 – 6:15 | Gatus en Mailpit – status en alert

**Browser:** <http://HOST:8082>.

1. Toon de vier groene endpoints en de uptimehistorie.
2. Terminal:

   ```bash
   docker compose stop ticketing
   ```

3. Wacht tot osTicket rood wordt (30–60 s).
4. Open Mailpit en toon de alertmail.
5. Terminal:

   ```bash
   docker compose start ticketing
   ```

6. Wacht tot osTicket weer groen is en toon de herstelmail.

**Vertel:**

> "Gatus controleert elke 30 seconden de services. Na twee fouten stuurt het
> een e-mail. Mailpit vangt die lokaal op, zodat de demo zonder externe
> SMTP-server werkt. Dit is de bonusfunctionaliteit."

### 6:15 – 7:00 | Persistentie, back-up en afsluiting

**Terminal:**

```bash
docker compose restart
make ps
./scripts/backup.sh
ls -lh backups/*/
```

**Browser:** toon dat het ticket en de wikipagina nog bestaan.

**Vertel:**

> "De data zit in named volumes en overleeft een herstart. Het back-upscript
> maakt een SQL-dump en archieven van alle volumes. De README en docs bevatten
> de volledige installatie-, beheer- en herstelprocedures. De stack start op
> een andere Docker-host met één script."

**Afsluiting:**

> "Bedankt voor het kijken."

## 4. Opname-tips

- Spreek rustig en vermijd lange stiltes.
- Laat credentials niet in beeld; blur ze achteraf of vul ze vooraf in.
- Gebruik een tweede venster voor de terminal zodat je niet hoeft te
  wisselen van scherm.
- Neem liever meerdere korte stukken op en monteer ze.
- Test de volledige flow één keer vóór de opname.
- Exporteer als MP4 (H.264) of WebM en controleer de audio.

## 5. Delen met de lectoren

- Upload de video naar Leho of deel een link (OneDrive, Google Drive) met de
  betrokken lectoren.
- Zet de link ook in de README of in `docs/09-oplevering.md`.
- Test de link in een incognitovenster: de video moet zonder account of met
  de juiste toegang speelbaar zijn.
- Vermeld in de begeleidende e-mail: naam, vak, repo-URL en videolink.

## 6. Fallback als de demo faalt

| Probleem | Snel oplossen |
|---|---|
| Poort bezet | `ss -ltnp \| grep 8090`, stop het andere proces of wijzig de poort |
| Container unhealthy | `docker compose logs <service>`, `docker compose restart <service>` |
| Gatus nog niet groen | 30–60 seconden wachten; `docker compose logs status` |
| Geen alertmail | Mailpit-inbox verversen; `docker compose logs status \| grep -i mail` |
| BookStack 500 | `docker compose logs wiki`; database-health controleren |
| Ticket kwijt | `docker compose logs ticketing`; volumes controleren |

Als iets niet lukt, toon je de werking aan de hand van de reeds gemaakte
screenshots en leg je uit wat je zou doen. Vermeld dit niet als "het werkt
niet", maar als "dit is mijn herstelprocedure".
