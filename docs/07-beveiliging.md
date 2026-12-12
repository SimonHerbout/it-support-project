# 07 – Beveiliging

## 1. Uitgangspunten

Deze stack is een **educatieve demo-omgeving**. De beveiliging is bewust
praktisch en verdedigbaar, maar niet bedoeld voor ongecontroleerde publicatie
op het internet. Dit hoofdstuk beschrijft wat geïmplementeerd is, welke
restrisico's bestaan en hoe je de omgeving productiewaardig maakt.

## 2. Geïmplementeerde maatregelen

| Maatregel | Implementatie |
|---|---|
| Geen secrets in git | `.env` wordt lokaal gegenereerd, staat in `.gitignore`, mode `600` |
| Zwakke standaardwachtwoorden vermijden | `setup.sh` genereert willekeurige wachtwoorden met `openssl rand` |
| Database niet publiek | `db` heeft geen `ports`-mapping; alleen intern bereikbaar |
| Netwerkisolatie | Eén user-defined bridge; geen `network_mode: host` |
| Least privilege | `no-new-privileges` op alle containers; geen `privileged` |
| Reproduceerbare images | Exacte versietags, geen `latest` |
| Healthchecks | Services starten pas na een gezonde database |
| Logging met rotatie | `json-file`, max. 10 MB × 3 per container |
| Herstartbeleid | `unless-stopped`, zodat een crash automatisch herstelt |
| Back-ups | SQL-dump + volume-archieven, restore getest |
| Gescheiden databases | Eigen database en gebruiker per applicatie |

## 3. Secrets

- `.env` bevat databasewachtwoorden, de osTicket-adminlogin, de
  BookStack-`APP_KEY` en de osTicket-salt.
- Het bestand wordt aangemaakt met `umask 077` en `chmod 600`.
- Deel `.env` nooit via chat, e-mail of git. Gebruik voor productie Docker
  secrets, een vault (Vault, SOPS, Ansible Vault) of een secrets manager.
- De BookStack-`APP_KEY` en de osTicket-salt zijn essentieel: verlies ervan
  kan sessies en versleutelde gegevens onbruikbaar maken.
- Na het delen van een scherm of video: controleer of geen secrets zichtbaar
  waren. Wijzig ze bij twijfel.

## 4. Netwerk

- Publiceer alleen de noodzakelijke poorten.
- Gebruik `BIND_ADDRESS=127.0.0.1` wanneer een reverse proxy op dezelfde host
  draait.
- Beperk de firewall tot het LAN of tot de lesomgeving.
- Publiceer **nooit** poort 3306. De database is bewust niet geëxposeerd.
- Mailpit heeft geen authenticatie. Publiceer de UI niet op het publieke
  internet; gebruik een VPN of SSH-tunnel voor extern beheer.

## 5. Authenticatie en autorisatie

- osTicket: admin, agents en eindgebruikers hebben gescheiden rollen.
- BookStack: rollen Admin/Editor/Viewer; boeken kunnen per rol of gebruiker
  beperkt worden.
- Wijzig onmiddellijk de standaard BookStack-login (`admin@admin.com` /
  `password`).
- Gebruik sterke, unieke wachtwoorden per persoon; deel geen adminaccount.
- MFA/SSO is niet ingebouwd. Voor productie: koppel een identity provider
  (SAML/OIDC) of plaats een authentiserende reverse proxy (bijv. Authelia,
  Keycloak) vóór de applicaties.

## 6. TLS en reverse proxy

Standaard draait de stack op HTTP. Voor productie:

- Zet een reverse proxy (Caddy, Traefik, nginx) met geldige TLS-certificaten
  vóór de stack.
- Publiceer de containerpoorten alleen op `127.0.0.1`.
- Stel `APP_URL` en `OST_HELPDESK_URL` in op de publieke HTTPS-URL's.
- Zet `OST_TRUSTED_PROXIES` zodat osTicket het echte client-IP en HTTPS
  detecteert.
- Forceer HTTPS en voeg beveiligingsheaders toe (HSTS, CSP, X-Frame-Options)
  in de proxy.
- Test met een tool zoals `testssl.sh` of SSL Labs.

## 7. Applicatie-specifieke aandachtspunten

### osTicket

- Verwijder of wijzig de standaardadmin na de installatie.
- Beperk het aantal adminaccounts.
- Gebruik captcha en rate limiting op het publieke ticketformulier als de
  helpdesk publiek bereikbaar is.
- Controleer uploadtypes en -groottes.
- Houd osTicket en de image up-to-date.

### BookStack

- Wijzig het standaardadminwachtwoord direct.
- Beperk uploadgroottes en toegestane bestandstypes.
- Gebruik de fijnmazige book permissions voor vertrouwelijke informatie.
- Maak regelmatig een back-up van `/config` (bevat uploads).

### MariaDB

- Geen publieke poort.
- Aparte gebruikers per applicatie (geen root in de applicaties).
- Sterke wachtwoorden.
- Back-ups versleutelen als ze buiten de host worden bewaard.
- Houd de image binnen de ondersteunde major versie.

### Gatus en Mailpit

- Gatus heeft geen login; beperk de netwerktoegang.
- Mailpit is een testtool, geen productiemailserver. Gebruik voor echte mail
  een SMTP-relay met TLS en authenticatie.
- Alertmails kunnen gevoelige informatie bevatten (hostnamen, foutmeldingen).

## 8. Back-ups en GDPR

- Tickets en wiki's kunnen persoonsgegevens bevatten (namen, e-mailadressen,
  logs). Behandel back-ups als vertrouwelijk.
- Versleutel back-ups bij opslag buiten de host (bijv. `gpg` of versleutelde
  cloudopslag).
- Beperk de bewaartermijn: oude back-ups verwijderen volgens het
  retentiebeleid.
- Zorg voor een verwerkingsregister en een DPIA als de omgeving echte
  persoonsgegevens verwerkt.
- Verwijder testdata vóór de oplevering als die persoonsgegevens bevat.

## 9. Restrisico's

| Risico | Impact | Mitigatie |
|---|---|---|
| Geen TLS standaard | Meeluisteren op het LAN | Reverse proxy + HTTPS |
| Geen MFA | Accountovername | IdP/MFA of sterke wachtwoorden |
| Mailpit zonder auth | Iedereen op het netwerk kan mails lezen | Netwerkbeperking/VPN |
| Gatus zonder auth | Statusinformatie zichtbaar | Netwerkbeperking |
| Single host | Uitval bij schijf-/hostfout | Back-ups + restore |
| Images kunnen kwetsbaarheden bevatten | Afhankelijk van CVE's | Regelmatig updaten |
| Geen rate limiting | Spam/brute force | Proxy/WAF/captcha |

## 10. Hardening-roadmap

1. Reverse proxy met TLS en security headers.
2. `BIND_ADDRESS=127.0.0.1` en firewallregels.
3. Externe SMTP-relay met TLS en authenticatie.
4. Centrale logging (Loki) en metrics (Prometheus/Grafana).
5. Automatische image-updates met renovate/dependabot en staging-tests.
6. Versleutelde offsite-back-ups en periodieke restore-oefeningen.
7. MFA/SSO via een identity provider.
8. Vulnerability scanning (Trivy) in CI.
