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

## Reflectie op AI-gebruik

**Wat AI goed deed:**
- Boilerplate code snel genereren (Bicep-modules, Flask-routes, KQL-queries)
- Consistente MITRE ATT&CK-mapping over alle componenten
- Foutberichten analyseren en fixes voorstellen

**Waar het team zelf ingegrepen heeft:**
- Azure-deployment fouten oplossen (regio, quota, permissions) — iteratief proces
- Security-relevante keuzes valideren (CVSS-scores, SQL injection verificeren)
- Realistische labscope bepalen (welke aanvallen haalbaar zijn vs. te complex)

**Beperkingen:**
- AI kon niet voorspellen welke Azure-regio's beschikbaar waren op de studentensubscriptie
- IMDS-aanval via Kudu SSH werkte niet zoals verwacht — andere aanpak gekozen
- AI-output altijd gecontroleerd op security-implicaties voor gebruik in labomgeving
