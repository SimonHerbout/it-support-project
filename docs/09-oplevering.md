# 09 – Oplevering en indienen

## 1. Wat moet er ingediend worden?

Volgens de opdracht minimaal:

- alle documentatie, inclusief een bruikbare README;
- de Docker Compose-file;
- een zip-file op Leho;
- een korte video, gedeeld met de betrokken lectoren;
- optioneel: een git-repository.

Deze repository bevat alle bronbestanden, scripts en Markdown-documentatie.
Het Word-verslag (`docs/Containerized IT support oplossing.docx`) staat bewust
niet in git (het is opgenomen in `.gitignore`), maar wordt wel in de Leho-zip
meegeleverd.

## 2. Repository

Verwachte naam: `it-support-project`
Eigenaar: `SimonHerbout`

```bash
git clone https://github.com/SimonHerbout/it-support-project.git
```

### 2.1 Eerste keer pushen

```bash
cd it-support-project
git init
git add .
git commit -m "Initial commit: IT support stack with osTicket, BookStack, MariaDB, Gatus and Mailpit"
git branch -M main
git remote add origin git@github.com:SimonHerbout/it-support-project.git
git push -u origin main
```

Of met GitHub CLI:

```bash
gh repo create SimonHerbout/it-support-project --public --source=. --push
```

> Controleer vóór het pushen dat `.env` **niet** in de commit zit:
>
> ```bash
> git status
> git ls-files | grep -E '^\.env$' && echo "STOP: .env is tracked" || echo "OK"
> ```

### 2.2 Repository delen met de lectoren

- Zet de repo op **public**, of voeg de lectoren toe als collaborator
  (Settings → Collaborators).
- Stuur de URL in de begeleidende e-mail.
- Controleer of de repo anoniem bereikbaar is als hij public is.

## 3. Zip maken voor Leho

### Optie A – schone zip zonder secrets en back-ups

```bash
cd ..
zip -r it-support-project.zip it-support-project \
  -x 'it-support-project/.env' \
  -x 'it-support-project/backups/*' \
  -x 'it-support-project/.git/*' \
  -x 'it-support-project/**/__pycache__/*'
```

### Optie B – via git archive (alleen gecommitte bestanden)

```bash
git archive --format=zip --prefix=it-support-project/ --output=../it-support-project.zip HEAD
# Het Word-verslag is gitignored en zit niet in git archive; voeg het toe:
(cd .. && zip it-support-project.zip \
  "it-support-project/docs/Containerized IT support oplossing.docx")
```

Dit is de schoonste methode: alleen bestanden die in git zitten, dus nooit
`.env`, back-ups of lokale logs, plus het Word-verslag dat je er expliciet aan
toevoegt.

### Controleer de inhoud

```bash
unzip -l it-support-project.zip | head -50
unzip -l it-support-project.zip | grep -E '\.env$' && echo "FOUT: .env in zip" || echo "OK: geen .env"
```

De zip moet minstens bevatten:

```text
it-support-project/
├── README.md
├── compose.yaml
├── .env.example
├── Makefile
├── config/
│   ├── gatus/config.yaml
│   └── mariadb/init-bookstack.sh
├── scripts/
│   ├── install-docker.sh
│   ├── setup.sh
│   ├── smoke-test.sh
│   ├── backup.sh
│   ├── restore.sh
│   ├── reset.sh
│   ├── test-alert.sh
│   └── wait-for-healthy.sh
├── docs/
│   ├── 01-architectuur.md
│   ├── ...
│   ├── 10-bronnen.md
│   └── Containerized IT support oplossing.docx
├── tests/
└── .github/workflows/ci.yml
```

## 4. Video

De demonstratievideo is opgenomen en staat online:
[Bekijk de demonstratievideo (OneDrive)](https://studenthowest-my.sharepoint.com/personal/simon_herbout_student_howest_be/_layouts/15/stream.aspx?id=%2Fpersonal%2Fsimon%5Fherbout%5Fstudent%5Fhowest%5Fbe%2FDocuments%2FMicroServices%2FContainerized%20IT%20support%20oplossing%2Emp4&share=cQruKZrtjgc%2DSZ0sL1lmDfoVEgUDSt387SkKjh0j6mJsCFKBMQ&referrer=StreamWebApp%2EWeb&referrerScenario=AddressBarCopied%2Eview%2E8211bd61%2Dd6a2%2D4f1e%2D9a25%2D8457ebf9b8b6)

- De video volgt het draaiboek in [`06-demo-video.md`](06-demo-video.md).
- Duur: 5–8 minuten.
- Getoond worden minstens:
  - de architectuur en `compose.yaml`;
  - de vijf draaiende containers;
  - een ticket aanmaken en behandelen;
  - een wikipagina met bijlage;
  - het statusdashboard;
  - de alertmail in Mailpit;
  - herstel en persistentie.
- De link staat op de titelpagina van het Word-verslag, in de tabel met de
  videolink, in de README en in dit document; de placeholder "nog in te vullen"
  is verwijderd.
- Test de link in een incognitovenster: de video moet met de juiste toegang
  speelbaar zijn. Gebruik een echte sharelink; een persoonlijke OneDrive-URL
  met `/my?id=...` werkt niet voor de lectoren.

## 5. E-mail naar de lectoren (sjabloon)

```text
Onderwerp: Oplevering IT-supportoplossing Docker Compose – Simon Herbout

Beste,

Hierbij mijn oplevering voor de opdracht IT-supportoplossing met Docker Compose.

Repository: https://github.com/SimonHerbout/it-support-project
Video:      https://studenthowest-my.sharepoint.com/personal/simon_herbout_student_howest_be/_layouts/15/stream.aspx?id=%2Fpersonal%2Fsimon%5Fherbout%5Fstudent%5Fhowest%5Fbe%2FDocuments%2FMicroServices%2FContainerized%20IT%20support%20oplossing%2Emp4&share=cQruKZrtjgc%2DSZ0sL1lmDfoVEgUDSt387SkKjh0j6mJsCFKBMQ&referrer=StreamWebApp%2EWeb&referrerScenario=AddressBarCopied%2Eview%2E8211bd61%2Dd6a2%2D4f1e%2D9a25%2D8457ebf9b8b6

De stack bevat:
- osTicket (ticketing)
- BookStack (knowledge base / bestanden)
- MariaDB (aparte database)
- Gatus (statusdashboard)
- Mailpit (bonus: e-mailalerts)

De volledige omgeving start met:
  ./scripts/setup.sh

Documentatie:
- README.md
- docs/01-architectuur.md t.e.m. docs/10-bronnen.md

De zip met alle documentatie en de compose-file is toegevoegd op Leho.

Met vriendelijke groeten,
Simon Herbout
```

## 6. Laatste controlelijst

### Functionaliteit

- [ ] `./scripts/install-docker.sh --dry-run` detecteert de juiste pakketbeheerder.
- [ ] `./scripts/setup.sh` werkt op een schone Docker-host.
- [ ] Vijf containers draaien en zijn healthy.
- [ ] osTicket: ticket aanmaken, beantwoorden, sluiten.
- [ ] BookStack: boek, pagina, bestand uploaden.
- [ ] MariaDB: aparte container, niet publiek.
- [ ] Gatus: vier endpoints, groen.
- [ ] Mailpit: alertmail bij een storing.
- [ ] Data overleeft `docker compose restart`.
- [ ] Back-up en restore werken.

### Documentatie

- [ ] README is bruikbaar zonder extra uitleg.
- [ ] Architectuur, installatie, gebruik, beheer, testplan, demo, security,
      troubleshooting, oplevering en bronnen aanwezig.
- [ ] Screenshots toegevoegd in `docs/images/`.
- [ ] Geen secrets in git of zip.
- [ ] Video-link toegevoegd en getest.

### Indienen

- [ ] Zip geüpload naar Leho.
- [ ] Git-repo gepusht en gedeeld.
- [ ] Video gedeeld met de lectoren.
- [ ] E-mail met links verstuurd.

## 7. Screenshots toevoegen

Maak screenshots van:

1. `make ps` met vijf gezonde containers;
2. osTicket-ticket in het agentpaneel;
3. BookStack-pagina met bijlage;
4. Gatus-dashboard met groene endpoints;
5. Gatus met osTicket rood;
6. Mailpit met de alertmail;
7. `./scripts/smoke-test.sh` met PASS-regels;
8. de mappenstructuur van de repo.

Sla ze op als `docs/images/01-...png` en verwijs ernaar in de README of het
testplan.
