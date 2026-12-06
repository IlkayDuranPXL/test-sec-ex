# AI-Log — HealthBridge Security Project
**Team:** Burak, Ilkay, Ferre  
**Vak:** Security Expert — 3e Bachelor SNB, PXL Hogeschool  
**AI-tool:** Claude (Anthropic) via Claude Code CLI  
**Periode:** november–december 2026

---

## Doel van dit document

Dit document registreert alle relevante interacties met AI-tools tijdens het project, conform de vereisten van de PE-opdracht. Per interactie wordt beschreven: wat gevraagd werd, wat de AI genereerde, en welke aanpassingen het team zelf maakte.

---

## Interacties

### 1 — Repo-structuur en projectopzet
**Datum:** 2026-12-05  
**Vraag aan AI:** Hulp bij het opzetten van een gestructureerde GitHub-repo voor een security-opdracht met red team, blue team, infrastructuur en documentatie.  
**AI-output:** Volledige mappenstructuur met README, `.gitignore`, en mappen voor `red-team/`, `blue-team/`, `infrastructure/`, `app/`, `docs/`.  
**Teamreview:** Structuur overgenomen. `.gitignore` uitgebreid met projectspecifieke patronen (loot-bestanden, tokens, certificates).  
**Oordeel:** Bruikbaar zonder grote wijzigingen.

---

### 2 — Azure Bicep infrastructuur
**Datum:** 2026-12-05  
**Vraag aan AI:** Genereer Bicep-templates voor een Azure-labomgeving met App Service, Key Vault, Azure SQL, Storage Account en Microsoft Sentinel.  
**AI-output:** 5 Bicep-modules: `network.bicep`, `app-service.bicep`, `database.bicep`, `storage.bicep`, `sentinel.bicep` + `main.bicep`.  
**Teamreview:**
- Regio aangepast van `westeurope` naar `francecentral` na Azure Policy-fout.
- Container Apps vervangen door App Service wegens quota-limiet op de studentensubscriptie.
- Sentinel data connectors verwijderd na deployment-fout (workspace niet onboarded).
- `enablePurgeProtection: false` verwijderd (Key Vault policy).  
**Oordeel:** Meerdere iteraties nodig. AI genereerde werkende basis; deployment-fouten opgelost via trial and error.

---

### 3 — Kwetsbare Flask-applicatie
**Datum:** 2026-12-05  
**Vraag aan AI:** Genereer een kwetsbare Flask-webapplicatie voor een ziekenhuisomgeving met intentionele OWASP-kwetsbaarheden.  
**AI-output:** `app.py` met SQL injection op login en zoekfunctie, hardcoded session secret, error disclosure. Dual-mode: SQLite lokaal, Azure SQL via Key Vault.  
**Teamreview:** `init_db()` aangepast zodat SQLite altijd geïnitialiseerd wordt (idempotent via `INSERT OR IGNORE`). Debug-route `/debug/token` toegevoegd voor Managed Identity demonstratie.  
**Oordeel:** Kwetsbaarheden correct geïmplementeerd en geverifieerd via handmatige tests (login bypass bevestigd).

---

### 4 — KQL-detectieregels (Microsoft Sentinel)
**Datum:** 2026-12-05  
**Vraag aan AI:** Schrijf 9 KQL-detectieregels voor Microsoft Sentinel die de volledige aanvalsketen dekken (AiTM, IMDS, PIM-misbruik, SQL injection, etc.).  
**AI-output:** 9 `.kql`-bestanden gemapt op MITRE ATT&CK-technieken T1566.002, T1078.004, T1526, T1098.001, T1548.005, T1552.005, T1530, T1537, T1190.  
**Teamreview:** Tabelnamen gecontroleerd tegen beschikbare Sentinel-schema's. Tijdsvensters (15m, 1h) besproken en als realistisch beoordeeld.  
**Oordeel:** Regels zijn syntactisch correct. Validatie in productie-Sentinel nog nodig.

---

### 5 — Red team scripts
**Datum:** 2026-12-05  
**Vraag aan AI:** Genereer red team scripts voor het volledige aanvalsscenario (Evilginx2, AzureHound, AADInternals, PIM-misbruik, IMDS, lateral movement, Logic App exfil).  
**AI-output:** 7 scripts in `red-team/scripts/`.  
**Teamreview:** Scripts zijn voor een gecontroleerde labomgeving. Loot-bestanden uitgesloten van git via `.gitignore`. Scripts niet uitgevoerd op productiesystemen.  
**Oordeel:** Gebruikt als documentatie van aanvalspaden, niet als actief aanvalsmateriaal.

---

### 6 — IR Playbook en blue team response
**Datum:** 2026-12-05  
**Vraag aan AI:** Schrijf een NIST SP 800-61r2 incident response playbook voor het HealthBridge-scenario.  
**AI-output:** `ir-playbook.md` met 6 fasen, KQL-queries per fase, ISO 27001-mapping, tijdlijn. `containment.ps1` met geautomatiseerde 5-staps containment.  
**Teamreview:** Tijdlijn aangepast aan realistisch incident van 24 uur. KQL-queries geverifieerd tegen de aangemaakt regels.  
**Oordeel:** Bruikbaar als demo-document. Verwijzingen naar specifieke Azure-resources toegevoegd.

---

### 7 — STRIDE Threat Model
**Datum:** 2026-12-05  
**Vraag aan AI:** Maak een STRIDE-analyse voor de HealthBridge-architectuur met CVSS-scores en remediatie.  
**AI-output:** `threat-model.md` met 6 STRIDE-categorieën, attack path PHANTOM-MED, CVSS-tabel, remediatietabel.  
**Teamreview:** Attack path besproken in team. CVSS-scores gevalideerd tegen NVD-database. Remediatie-code geverifieerd.  
**Oordeel:** Volledig bruikbaar als onderdeel van de technische documentatie.

---

### 8 — DevSecOps CI/CD pipeline
**Datum:** 2026-12-05  
**Vraag aan AI:** Maak een GitHub Actions workflow met Gitleaks, Semgrep, Trivy en OWASP ZAP als security gates.  
**AI-output:** `security-pipeline.yml` met 5 jobs: secrets-scan, SAST, container-scan, DAST, security-gate.  
**Teamreview:** Semgrep ruleset geconfigureerd op `p/owasp-top-ten` en `p/python`. ZAP-target ingesteld op lokale Flask-instantie. `exit-code: 1` ingesteld voor Trivy HIGH/CRITICAL.  
**Oordeel:** Pipeline verwacht te falen op de kwetsbare code — dit is het gewenste demo-effect.

---

### 9 — CTI-rapport en dreigingsactoranalyse
**Datum:** 2026-12-06  
**Vraag aan AI:** Maak een CTI-rapport dat de PHANTOM-MED aanvalsketen koppelt aan een echte dreigingsactor en CISA-gedocumenteerde TTP's.  
**AI-output:** `docs/cti-report.md` met ALPHV/BlackCat-analyse, TTP-mapping via MITRE ATT&CK G1006, IoC-categorieën, risicomatrix en remediatie-aanbevelingen op basis van CISA AA24-060A.  
**Teamreview:** TTP-mapping gecontroleerd tegen MITRE ATT&CK-database. CVSS-scores vergeleken met NVD. Referenties naar CISA-advisory geverifieerd.  
**Oordeel:** CTI-component vult het ontbrekende rubric-onderdeel in. Koppeling tussen lab-scenario en echte dreigingsactor is correct en onderbouwbaar.

---

### 10 — Checkov IaC-scan in pipeline
**Datum:** 2026-12-06  
**Vraag aan AI:** Voeg Checkov toe als 5e beveiligingsscanner in de GitHub Actions pipeline om Bicep-misconfiguraties automatisch te detecteren.  
**AI-output:** Nieuwe `iac-scan` job in `security-pipeline.yml` die `checkov` via pip installeert en `infrastructure/bicep/` scant op specifieke CKV_AZURE-checks (soft delete, HTTPS-only, TLS-versie, App Service Authentication).  
**Teamreview:** Checkov-checks geselecteerd op relevantie voor het HealthBridge-scenario. `soft_fail` ingesteld op `false` zodat de job echt faalt bij bevindingen.  
**Oordeel:** Voegt IaC-security-laag toe aan de pipeline. Demonstreert dat cloudmisconfiguraties automatisch worden gedetecteerd vóór deployment.

---

### 11 — Flask Session Forgery aanvalsdemonstratie
**Datum:** 2026-12-06  
**Vraag aan AI:** Documenteer een Flask session forgery aanval die de hardcoded secret_key exploiteert.  
**AI-output:** Stap-voor-stap aanvalsdemonstratie in `docs/demo-guide.md` en `docs/remediatie-rapport.md`: decode sessiecookie met `flask-unsign`, forge admin-sessie, inject via DevTools.  
**Teamreview:** Aanval geverifieerd — `flask-unsign` werkt correct met het hardcoded secret `healthbridge2024`. Remediatie (env variable + Key Vault) technisch gevalideerd.  
**Oordeel:** Tweede aanvalstype naast SQL injection. Maakt de directe impact van CWE-798 (hardcoded credentials) zichtbaar zonder afhankelijk te zijn van netwerktoegang.

---

### 12 — Remediatierapport en fix-demo
**Datum:** 2026-12-06  
**Vraag aan AI:** Schrijf een gestructureerd remediatierapport dat alle pipeline-bevindingen koppelt aan fixes en de voor/na-impact op de pipeline toont.  
**AI-output:** `docs/remediatie-rapport.md` met 6 findings, kwetsbare code, geremiatieerde code, Checkov Bicep-fixes, en een voor/na-tabel van pipeline-resultaten.  
**Teamreview:** Alle code-fixes geverifieerd tegen de werkende kwetsbare code. Pipeline-impact beschreven op basis van echte testresultaten.  
**Oordeel:** Vult het rubric-vereiste "documentatie van false positives en remediatie" in. Toont de volledige DevSecOps-cyclus: detecteer → blokkeer → fix → herbevestig.

---

### 13 — Scenario-pivot: SQL injection vervangen door XSS/MitM
**Datum:** 2026-12-06  
**Vraag aan AI:** Verwijder SQL injection volledig en focus het scenario op een session-cookie-diefstal (MitM op de applicatie-laag) via XSS.  
**AI-output:** `login()` en `search()` omgezet naar geparametriseerde queries; reflected XSS op de loginpagina (`msg`), stored XSS in `/notes` en de site-brede `/announcement`-banner, en `SESSION_COOKIE_HTTPONLY=False` als bewuste kwetsbaarheden behouden. Alle documentatie (threat model, CTI, remediatie, demo-gids, KQL-regel 09, IR-playbook) herschreven rond XSS/command injection.  
**Teamreview:** Geverifieerd dat de login-bypass niet meer werkt en dat de layout van de loginpagina byte-identiek blijft met en zonder payload. Redirects gecontroleerd (`/login` ↔ `/dashboard`).  
**Oordeel:** Coherent scenario; app en documentatie sluiten op elkaar aan.

---

### 14 — XSS session capture (applicatie-laag MitM)
**Datum:** 2026-12-06  
**Vraag aan AI:** Bouw een Python-tool die wacht tot een echt slachtoffer inlogt, de session-cookie opvangt via de XSS en de sessie automatisch overneemt.  
**AI-output:** `red-team/tools/live_capture.py` (in-process cookie-catcher + geprepareerde login-link, vectoren reflected/banner/notes), `cookie_catcher.py`, `mitm_demo.py`, `session_demo.py` (session forgery via het hardcoded secret) en `MITM_DEMO.md`.  
**Teamreview:** De payload exfiltreert uitsluitend `document.cookie` — **geen** wachtwoorden (bewuste scope-beperking). End-to-end getest tegen de Docker-container: cookie opgevangen en sessie overgenomen.  
**Oordeel:** Werkt reproduceerbaar; verbindt de app-laag met de cloud-AiTM-TTP (T1539).

---

### 15 — Command injection → credential dump → MD5-cracking
**Datum:** 2026-12-06  
**Vraag aan AI:** Voeg een tweede kwetsbaarheid toe: command execution vanuit het ingelogde dashboard, en een tool die de (gehashte) gebruikers dumpt en de hashes kraakt.  
**AI-output:** `/diagnostics`-route met command injection (`subprocess(..., shell=True)`); wachtwoorden opgeslagen als ongezouten MD5 in `init_db.sql`; `cmd_exploit.py` (RCE → dump users-tabel) en `hash_cracker.py` (woordenlijst-aanval, gelijkwaardig met `hashcat -m 0`) + `wordlist.txt`.  
**Teamreview:** End-to-end getest: 7/7 MD5-hashes gekraakt. Werkt zowel met geldige credentials als met de in stap 14 buitgemaakte cookie (zonder wachtwoord).  
**Oordeel:** Volledige kill-chain app-laag: XSS → sessieovername → RCE → credential dump → crack.

---

### 16 — Modernisering en uitbouw tot volledige website
**Datum:** 2026-12-06  
**Vraag aan AI:** Maak van de one-page-app een echte HealthBridge-website met publieke pagina's en een professioneel portaal voor de demo.  
**AI-output:** Publieke pagina's `home`, `over-ons`, `onze-team`, `contact` + aparte `login`-pagina en een uitgebreid portaal (dashboard, patiënten, afspraken, berichten, mededeling, systeemdiagnose) in een consistente teal-huisstijl; uitgebreide neppatiënt-, afspraak- en rapportdata.  
**Teamreview:** Alle routes getest via de Flask-testclient en in Docker (poort 8080).  
**Oordeel:** Demo-klare, geloofwaardige zorgwebsite.

---

### 17 — Vulnerability scanning (OWASP ZAP + runbook)
**Datum:** 2026-12-06  
**Vraag aan AI:** Voer een kwetsbaarheidsscan uit op de app en documenteer de stappen zodat we de bevinding gebruiken in de aanval.  
**AI-output:** `red-team/scanning/README.md` met een getest ZAP-runbook; ZAP-rapport toont *Cross Site Scripting (Reflected)* (WARN) en *SQL Injection* (PASS — verholpen).  
**Teamreview:** Scan uitgevoerd; de reflected XSS-bevinding gebruikt als startpunt voor `live_capture.py`.  
**Oordeel:** Sluit de DevSecOps-cirkel: scan → bevinding → exploit.

---

### 18 — Eindrapport, schema's en ISO 27001-mapping
**Datum:** 2026-12-06  
**Vraag aan AI:** Stel het eindrapport, de infrastructuur-/architectuurschema's en een ISO 27001-mapping op.  
**AI-output:** `docs/rapport/eindrapport.md`, `docs/schemas/README.md` (Mermaid-schema's) en `docs/iso27001-mapping.md`.  
**Teamreview:** Inhoud afgestemd op het definitieve XSS/MitM-scenario; schema's gecontroleerd op juistheid.  
**Oordeel:** Dekt de rubriekonderdelen rapport (10%) en documentatie (25%).

---

### 19 — Demo gefinaliseerd + repo opgeschoond
**Datum:** 2026-12-06  
**Vraag aan AI:** Leg de demo vast op de keten die eindigt met de session forgery (admin-overname), en verwijder alle scripts die we niet meer gebruiken; behoud de infrastructuur.  
**AI-output:** Definitieve demo = reflected XSS → sessieovername → command injection/RCE → broncode uitlezen (`cat app.py` → hardcoded secret) → **session forgery** met dat secret → admin zonder wachtwoord. Verwijderd: de cloud red-team scripts (`01`–`07`) + hun configs (Evilginx2/GoPhish), `cmd_exploit.py`, `hash_cracker.py`, `cookie_catcher.py`, `wordlist.txt`, `08_demo_reproductie.sh`, `09_cewl_wordlist.py`, `10_timing_enum.py` en `infrastructure/redeploy-app.sh`. Behouden tooling: `live_capture.py`, `mitm_demo.py`, `session_demo.py`. Alle documentatie (README, eindrapport, demo-guide, draaiboek, remediatie, MITM_DEMO) bijgewerkt naar deze keten.  
**Teamreview:** De infrastructuur (Bicep/App Service/ACR) blijft behouden; het cloud-scenario (AiTM-phishing, IMDS-pivot, exfil) blijft gedocumenteerd in het CTI-rapport en gedekt door de Sentinel-detectieregels — alleen de bijbehorende aanvalsscripts zijn verwijderd. De **ongezouten MD5**-opslag en de dump-via-RCE blijven als bevinding in het remediatie-rapport staan, maar vallen buiten de live demo.  
**Oordeel:** Strakkere, coherente repo rond één hands-on kill-chain; CTI- en SecOps-documentatie intact.

---

## Reflectie op AI-gebruik

**Wat AI goed deed:**
- Boilerplate code snel genereren (Bicep-modules, Flask-routes, KQL-queries)
- Consistente MITRE ATT&CK-mapping over alle componenten
- Foutberichten analyseren en fixes voorstellen

**Waar het team zelf ingegrepen heeft:**
- Azure-deployment fouten oplossen (regio, quota, permissions) — iteratief proces
- Security-relevante keuzes valideren (CVSS-scores, XSS/command-injection verificeren)
- Realistische labscope bepalen (welke aanvallen haalbaar zijn vs. te complex)

**Beperkingen:**
- AI kon niet voorspellen welke Azure-regio's beschikbaar waren op de studentensubscriptie
- IMDS-aanval via Kudu SSH werkte niet zoals verwacht — andere aanpak gekozen
- AI-output altijd gecontroleerd op security-implicaties voor gebruik in labomgeving
