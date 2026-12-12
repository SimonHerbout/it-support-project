# 03 – Gebruik van de omgeving

Dit hoofdstuk beschrijft de dagelijkse werking: tickets, wiki-artikels,
bestanden, statusmonitoring en e-mail. Alle URL's gebruiken `HOST` en de
standaardpoorten. Vervang `HOST` door het IP of de DNS-naam van je Docker-host.
Gebruik niet `localhost` wanneer je browser op een andere machine draait; dan
verwijst `localhost` naar je eigen pc. Met `make urls` zie je de actuele URL's
uit `.env`.

## 1. Overzicht van de gebruikersrollen

| Rol | Dienst | Wat kan die doen? |
|---|---|---|
| Eindgebruiker | osTicket gebruikersportaal | Ticket aanmaken, status opvolgen, reageren |
| Support agent | osTicket agentpaneel | Tickets beheren, antwoorden, toewijzen, sluiten |
| Administrator | osTicket adminpaneel | Departementen, SLA's, help topics, e-mail, agents |
| Redacteur | BookStack | Boeken, hoofdstukken, pagina's en bestanden beheren |
| Beheerder | BookStack instellingen | Gebruikers, rollen en rechten beheren |
| IT-beheerder | Gatus / Mailpit | Status opvolgen, alerts en logboeken bekijken |

## 2. osTicket – ticketing

### 2.1 Een ticket aanmaken als eindgebruiker

1. Open `http://HOST:8090`.
2. Klik op **Open a New Ticket**.
3. Vul **Email Address** en **Full Name** in.
4. Kies een **Help Topic** (bijvoorbeeld *General Inquiry*).
5. Vul **Subject** en **Issue Summary** in.
6. Voeg eventueel een **bijlage** toe (PDF, screenshot, logbestand).
7. Klik op **Create Ticket**.

Het ticketnummer verschijnt bovenaan. De gebruiker kan de status later
opvolgen via **Check Ticket Status** met het e-mailadres en ticketnummer.

> Bestanden worden opgeslagen in het volume `osticket-attachments` en blijven
> bewaard na een herstart.

### 2.2 Een ticket behandelen als agent

1. Open `http://HOST:8090/scp/`.
2. Log in met het admin-e-mailadres en wachtwoord uit `.env`:

   ```bash
   grep -E 'OST_ADMIN_EMAIL|OST_ADMIN_PASSWORD' .env
   ```

   osTicket dwingt bij de eerste login een wachtwoordwijziging af. Kies een
   sterk wachtwoord en bewaar het veilig. De waarde in `.env` is alleen de
   initiële waarde; osTicket bewaart het nieuwe wachtwoord in de database.

3. Open **Tickets → Open** en klik op het ticket.
4. Gebruik **Post Reply** om te antwoorden, of **Post Internal Note** voor een
   interne notitie.
5. Wijzig **Ticket Status** (Open → In Progress → Resolved → Closed).
6. Wijs het ticket toe aan een agent of transfer naar een departement.
7. Voeg indien nodig een bijlage toe en klik op **Update**.

### 2.3 Structuur instellen (admin)

| Instelling | Pad in osTicket |
|---|---|
| Departementen | Admin Panel → Agents → Departments |
| Teams | Admin Panel → Agents → Teams |
| SLA's | Admin Panel → Manage → SLA |
| Help topics | Admin Panel → Manage → Help Topics |
| Ticketfilters | Admin Panel → Manage → Ticket Filters |
| E-mailaccounts | Admin Panel → Emails → Emails |
| Systeeminstellingen | Admin Panel → Settings |

Na de eerste login horen minstens deze stappen bij de configuratie:

1. Wijzig de helpdesknaam en het standaard-e-mailadres.
2. Maak een echt departement aan (bijvoorbeeld *IT Support*).
3. Maak een SLA aan (bijvoorbeeld *P1 – 4 uur*).
4. Voeg een agent toe en koppel die aan het departement.
5. Test het volledige traject: ticket aanmaken → agent antwoordt → gebruiker
   ziet het antwoord.

### 2.4 osTicket laten mailen via Mailpit (optioneel)

1. Admin Panel → **Emails → Emails → Add New Email**.
2. Kies **SMTP** en vul in:

   | Veld | Waarde |
   |---|---|
   | Hostname | `mailpit` |
   | Port | `1025` |
   | Authentication | *None* |
   | TLS | *uit* |

3. Sla op en klik op **Set as Default**.
4. Maak een testticket aan en controleer of de bevestigingsmail in Mailpit
   (`http://HOST:8025`) verschijnt.

Mailpit is een test-SMTP-server: mails worden opgevangen en **niet** naar het
internet verzonden. Voor echte mail vervang je `mailpit` door een echte
SMTP-server.

## 3. BookStack – knowledge base

### 3.1 Eerste login

1. Open `http://HOST:8081`.
2. Log in met:
   - e-mail: `admin@admin.com`
   - wachtwoord: `password`
3. Klik rechtsboven op je avatar → **Edit Profile** en wijzig onmiddellijk het
   wachtwoord en het e-mailadres.

### 3.2 Een boek en pagina's maken

1. Klik in de bovenbalk op **Books**.
2. Klik op **Create New Book**.
3. Vul een **Name** (bijvoorbeeld *IT Support Knowledge Base*) en een
   **Description** in.
4. Open het boek en klik op **Create New Page** of **New Chapter**.
5. Geef de pagina een titel en schrijf de inhoud.
6. Klik op **Save Page**.

Aanbevolen structuur:

```text
IT Support Knowledge Base
├── 1. Onboarding
│   ├── Account aanvragen
│   └── VPN installeren
├── 2. Veelvoorkomende problemen
│   ├── Printer werkt niet
│   └── Wachtwoord vergeten
└── 3. Procedures
    ├── Ticket prioriteiten
    └── Back-up herstellen
```

### 3.3 Bestanden delen

- **Afbeeldingen**: sleep een afbeelding in de editor of gebruik de
  afbeeldingsknop.
- **Bijlagen**: klik in de pagina-editor op **Attach files** en selecteer een
  bestand. BookStack toont de bijlagen onderaan de pagina.
- **Grote bestanden**: de LinuxServer-image staat standaard uploads tot 100 MB
  toe. Pas dit aan in `/config/php/php-local.ini` als je grotere bestanden
  nodig hebt.
- Bestanden worden opgeslagen in het volume `bookstack-config` en overleven
  een herstart.

### 3.4 Gebruikers en rechten

1. Ga naar **Settings → Users → Create New User**.
2. Kies een rol:
   - **Admin**: volledige toegang;
   - **Editor**: inhoud beheren;
   - **Viewer**: alleen lezen.
3. Beperk gevoelige boeken via **Book → Permissions → Restrict** en kies de
   gebruikers of rollen die toegang krijgen.

### 3.5 Zoeken en exporteren

- Gebruik de zoekbalk bovenaan voor full-text zoeken in pagina's.
- Een pagina of boek kan geëxporteerd worden via het **Export**-menu
  (HTML, PDF of Markdown, afhankelijk van de configuratie).
- De wiki is de centrale plaats voor procedures, runbooks en lesmateriaal.

## 4. Gatus – statusdashboard

Open `http://HOST:8082`.

- De dashboardpagina toont per groep de status, responstijd en uptime.
- Klik op een endpoint voor de details en de laatste resultaten.
- Groen = gezond, rood = alert, grijs = nog geen resultaat.
- De status wordt elke 30 seconden vernieuwd.

### 4.1 Een fictieve service toevoegen

Open `config/gatus/config.yaml`, voeg een endpoint toe en herstart:

```yaml
  - name: "Fictieve klanten-API"
    group: "Externe diensten"
    url: "https://example.invalid/health"
    interval: 30s
    conditions:
      - "[STATUS] == 200"
    alerts:
      - type: email
        failure-threshold: 2
        success-threshold: 2
        description: "Klanten-API is niet bereikbaar"
        send-on-resolved: true
```

```bash
docker compose restart status
```

Dit endpoint zal rood worden en een alertmail sturen. Het is een goede manier
om de alerting te demonstreren zonder een echte service te stoppen.

### 4.2 Een echte storing simuleren

```bash
docker compose stop ticketing
```

Na ongeveer een minuut wordt osTicket rood en verschijnt er een mail in
Mailpit. Herstart daarna:

```bash
docker compose start ticketing
```

Het volledige scenario is geautomatiseerd in `./scripts/test-alert.sh`.

## 5. Mailpit – inbox

Open `http://HOST:8025`.

- **Inbox**: alle opgevangen mails.
- **Search**: filter op afzender, ontvanger of onderwerp.
- **Message view**: bekijk de HTML/tekstversie en headers.
- **Delete all**: leeg de inbox (handig voor een demo).

Standaard ontvangt Mailpit de alerts van Gatus. osTicket kan, na de
configuratie uit §2.4, ook via Mailpit mailen.

## 6. End-to-end demo-scenario

Dit scenario toont alle functionele vereisten in één flow:

1. **Ticket aanmaken** in osTicket als eindgebruiker.
2. **Ticket behandelen** in het agentpaneel: antwoorden en sluiten.
3. **Wiki-artikel** maken in BookStack met de oplossing en een bijlage.
4. **Status bekijken** in Gatus: alle services groen.
5. **Storing simuleren**: `docker compose stop ticketing`.
6. **Alert aantonen**: Gatus wordt rood, Mailpit bevat de alertmail.
7. **Herstel**: `docker compose start ticketing`, Gatus wordt weer groen.
8. **Persistentie aantonen**: `docker compose restart` en daarna controleren
   dat ticket, wiki-pagina en bijlage nog bestaan.

## 7. Veelgebruikte URLs

| Functie | URL |
|---|---|
| osTicket gebruikersportaal | `http://HOST:8090/` |
| osTicket agentpaneel | `http://HOST:8090/scp/` |
| osTicket adminpaneel | `http://HOST:8090/scp/admin.php` |
| BookStack | `http://HOST:8081/` |
| BookStack login | `http://HOST:8081/login` |
| Gatus | `http://HOST:8082/` |
| Gatus API | `http://HOST:8082/api/v1/endpoints/statuses` |
| Mailpit | `http://HOST:8025/` |
| Mailpit API | `http://HOST:8025/api/v1/messages` |
