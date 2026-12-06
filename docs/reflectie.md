# Reflectie — HealthBridge Security Project
**Team:** Burak, Ilkay, Ferre  
**Datum:** december 2026

---

## Technische keuzes

### Waarom Azure (App Service + Sentinel)?
We kozen voor Azure omdat de cursus Security Expert expliciete aandacht besteedt aan cloud security. Azure App Service bood een eenvoudigere deployment dan Container Apps (we botsten op een quota-limiet van de studentensubscriptie). Sentinel met KQL gaf ons een volwaardige SIEM zonder extra beheerslast.

### Waarom een kwetsbare Flask-app?
Een zelf gebouwde kwetsbare applicatie geeft volledige controle over de aanvalsvectoren. OWASP A02, A03 en A05 zijn bewust ingebouwd — niet toevallig aanwezig — zodat we ze precies kunnen demonstreren en ook exact weten hoe ze verholpen worden.

### Waarom GitHub Actions voor de DevSecOps pipeline?
GitHub Actions integreert native met onze repo en is gratis voor publieke repositories. De combinatie Semgrep + Trivy + Gitleaks + OWASP ZAP dekt zowel SAST, SCA, secrets scanning als DAST — vier van de vijf OWASP DevSecOps-lagen in één pipeline.

### Waarom Bicep in plaats van Terraform?
Bicep is Microsoft-native, lichter van syntax en heeft directe ARM-integratie. Voor een Azure-only project is het de logische keuze. Terraform zou meer waarde toevoegen in een multi-cloud scenario.

---

## Wat goed werkte

- De kwetsbare app werkt zoals bedoeld: de volledige app-laag kill-chain (XSS session capture → sessieovername → command injection/RCE → source disclosure → session forgery/admin-overname) is reproduceerbaar
- De STRIDE-analyse hielp om de scope scherp te houden en de aanvalspaden te documenteren voordat we begonnen te bouwen
- De 10 KQL-regels dekken de volledige kill chain — van phishing tot exfiltratie
- GitHub Actions pipeline is volledig geautomatiseerd: bij elke push draait de volledige security scan

---

## Uitdagingen en leerpunten

### Azure-regio's en subscriptielimieten
De studentensubscriptie had onverwachte beperkingen: `westeurope` en `swedencentral` waren geblokkeerd door Azure Policy, en Container Apps had een quota-limiet van 1 omgeving (al in gebruik). We leerden hoe je actieve beleidsregels opvraagt (`az policy assignment list`) en hoe je een deployment-architectuur aanpast aan beschikbare quota.

### IMDS vs. App Service MSI
We ontdekten dat Azure App Service het Managed Identity token niet via het klassieke IMDS-eindpunt (`169.254.169.254`) aanbiedt, maar via een eigen intern endpoint (`IDENTITY_ENDPOINT`). Dit endpoint is wel beschikbaar voor het app-process, maar niet voor een Kudu SSH-sessie. Dit toont aan dat cloud-security in de praktijk vaak anders werkt dan de documentatie suggereert.

### Scenario-focus: van SQL injection naar session-diefstal
Oorspronkelijk gebruikten we SQL injection als initiële toegang. We kozen er bewust voor dit te vervangen door een **cross-site scripting → session hijacking**-keten, omdat die naadloos aansluit bij ons CTI-scenario (ALPHV steelt sessies/credentials via AiTM-phishing, MITRE T1539). Zo vertellen app-laag en cloud-laag hetzelfde verhaal: diefstal van sessiemateriaal. Een bewuste scope-keuze was dat onze payload **uitsluitend de session-cookie** exfiltreert en nooit wachtwoorden — we tonen de kwetsbaarheid zonder credential-harvesting in te bouwen.

### Shift-left vs. live exploitatie
Aanvankelijk focusten we op live exploitatie van cloud-aanvallen (IMDS token theft, lateral movement). We leerden dat voor een AppSec-opdracht de DevSecOps-aanpak — kwetsbaarheden detecteren vóór deployment — minstens even waardevol is als de live aanval. Shift-left security voorkomt het probleem aan de bron.

---

## Wat we anders zouden doen

| Keuze | Alternatief |
|-------|-------------|
| App Service (Basic B1) | Container Instances voor goedkopere IMDS-demo |
| SQLite als lokale fallback | PostgreSQL voor consistentere test-omgeving |
| Handmatige Key Vault policy | RBAC-based Key Vault (geen access policies meer) |
| Evilginx2 als theoretisch onderdeel | GoPhish + Evilginx2 lab op eigen VPS voor live AiTM-demo |

---

## Koppeling met cursusinhoud

| Cursusonderdeel | Toepassing in project |
|----------------|-----------------------|
| AppSec (OWASP Top 10) | A02, A03, A05 intentioneel ingebouwd + gedetecteerd |
| Security Operations | Sentinel KQL-regels, workbook, alerting |
| DevSecOps | GitHub Actions pipeline met 4 security scanners |
| Threat Intelligence | MITRE ATT&CK-mapping over alle componenten |
| Incident Response | NIST SP 800-61r2 playbook + geautomatiseerde containment |
| Cloud Security | Azure RBAC misconfiguraties, Key Vault, Managed Identity |

---

## Verdeling teamwerk

| Onderdeel | Verantwoordelijke |
|-----------|------------------|
| Azure infrastructuur (Bicep) | Ilkay |
| Kwetsbare Flask-app | Ilkay |
| Red team scripts | Burak |
| KQL-detectieregels | Ferre |
| IR Playbook + containment | Ferre |
| DevSecOps pipeline | Ilkay |
| Threat model (STRIDE) | Burak |
| Documentatie + demo-guide | Samen |
