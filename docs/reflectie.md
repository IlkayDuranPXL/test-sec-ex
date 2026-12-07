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

---

## Persoonlijke reflecties

### Ilkay Duran

**Technisch leerpunt:**  
Dit project was de eerste keer dat ik een volledige DevSecOps-pipeline van nul heb opgebouwd. Het samenspel tussen Gitleaks, Semgrep, Trivy, OWASP ZAP en Checkov in één pipeline — waarbij de Security Gate als blokkade fungeert — maakte concreet wat "shift-left security" in de praktijk betekent. Bijzonder waardevol was het debuggen van de Semgrep-job: een ongeldige severity-waarde zorgde voor een stille crash, waardoor ik leerde hoe je pipeline-fouten methodisch opspoort en niet blindelings op de output vertrouwt.

De Azure Bicep-infrastructuur leerde me hoe IaC en security onlosmakelijk verbonden zijn: een over-geprivilegieerde Managed Identity in een `.bicep`-bestand is een beveiligingslek in code, niet enkel in de cloud. Het koppelen van diagnostic settings aan Microsoft Sentinel via Bicep — zodat `AppServiceHTTPLogs` en `AppServiceConsoleLogs` automatisch naar de SIEM stromen — maakte de link tussen infrastructuur en detectie voor mij heel tastbaar.

Het grootste technische struikelblok was de XSS-demo op de Azure-instantie: de browser blokkeerde een HTTP-beacon vanuit een HTTPS-pagina (mixed content). Dit dwong me om ngrok te configureren als HTTPS-tunnel en de `live_capture.py`-tool aan te passen met een `--catcher-url`-parameter. Dat soort real-world debugging — waarbij theorie botst op browserbeveiliging — leer je niet uit een cursus.

**Persoonlijk leerpunt:**  
Ik heb geleerd om niet te snel te vertrouwen op het resultaat van een tool, maar altijd de onderliggende werking te begrijpen. AI-assistentie versnelde de structuur en boilerplate aanzienlijk, maar elke keuze — welke scanner, welke severity, welke Bicep-parameter — moest ik zelf valideren en bijsturen waar nodig. De samenwerking in een driehoek waarbij elke persoon een ander deel van de security-stack beheert, vergde expliciete afstemming: wat Burak aanvalt, moet Ferre detecteren, en wat ik bouw moet beide mogelijk maken.

---

### Ibrahim Burak Karaalp

**Technisch leerpunt:**  
Als red team-verantwoordelijke leerde ik hoe een realistische aanvalsketen wordt opgebouwd zonder ooit een wachtwoord te gebruiken. De combinatie van reflected XSS (sessiecookie stelen) en command injection (broncode uitlezen) illustreert hoe kwetsbaarheden in de applicatielaag elkaar versterken. Bijzonder waardevol was de STRIDE-analyse: door elke dreiging te categoriseren (Spoofing, Tampering, Elevation of Privilege) kon ik gerichter aanvalsscenario's uitwerken die het gehele aanvalspad dekten.

De koppeling van onze aanval aan MITRE ATT&CK — T1539 (Steal Web Session Cookie), T1190 (Exploit Public-Facing App), T1078 (Valid Accounts) — maakte de abstracte frameworks concreet. CTI is pas zinvol als je de link kunt leggen tussen een echte dreigingsactor (ALPHV/BlackCat, CISA AA24-060A) en de technische aanvalsstappen die je zelf uitvoert.

**Persoonlijk leerpunt:**  
Ethisch hacken vereist een strikter kader dan ik aanvankelijk dacht. Onze payload exfiltreert bewust alleen de session-cookie — nooit wachtwoorden, nooit patiëntdata buiten de labomgeving. Die scope-discipline is geen beperking maar een professionele vereiste. Ik begrijp nu beter waarom penetratietesters een schriftelijk mandaat nodig hebben en waarom elke aanvalsstap gedocumenteerd wordt.

---

### Ferre De Swert

**Technisch leerpunt:**  
De ontwikkeling van 10 KQL-detectieregels voor Microsoft Sentinel leerde me hoe detection engineering werkt: je vertaalt een aanvalstechniek (bv. session forgery via CWE-798) naar een meetbare afwijking in logdata (geprivilegieerde actie zonder voorafgaande login, via een anti-join op `AppServiceConsoleLogs`). Het verschil tussen een SIEM die logt en een SIEM die detecteert, zit in de precisie van die queries — te breed geeft alert fatigue, te smal mist aanvallen.

Het opzetten van het incident-responseplan op basis van NIST SP 800-61r2 bracht structuur in wat anders een chaotische reactie zou zijn. Stap voor stap — van detectie over containment tot eradicatie en herstel — maakt duidelijk dat IR een proces is, geen ad-hoc activiteit. Het geautomatiseerde containment-script (`containment.ps1`) vertaalde dat proces naar uitvoerbare code.

**Persoonlijk leerpunt:**  
Ik leerde dat blue team en red team onlosmakelijk verbonden zijn: je kunt geen goede detectieregel schrijven als je niet begrijpt hoe de aanval werkt, en omgekeerd kun je geen effectieve aanval uitvoeren zonder te weten wat de verdediging kan zien. Dit project heeft mij overtuigd van de waarde van een purple team-aanpak: aanvallers en verdedigers die samenwerken om het systeem te versterken.

---

## AI-gebruik

Dit project is ontwikkeld met ondersteuning van **Claude (Anthropic)** als AI-assistent. Het volledige AI-log staat in `docs/ai-log.md`.

**Wat AI heeft bijgedragen:** structuur voor de kwetsbare Flask-app, Semgrep-regelstructuur, pipeline-architectuur, eerste drafts van KQL-detectieregels en Bicep-modules, CTI-analyse op basis van publieke CISA-bronnen.

**Wat het team zelf heeft gedaan:** alle live aanvallen uitvoeren en documenteren op de draaiende Azure-instantie, de pipeline debuggen over meerdere sessies (Semgrep crash, ngrok mixed content, Bicep location conflict, ACR-credentials herstellen na redeploy), alle AI-output valideren en bijsturen waar onjuist, en kritisch beoordelen welke keuzes wel of niet werkten in de praktijk.

**Conclusie over AI als leertool:** AI versnelt structuur en boilerplate, maar geeft geen inzicht. Elk concept — STRIDE, MITRE ATT&CK, KQL anti-join, Flask session signing — moesten we zelf begrijpen om het te kunnen uitleggen, debuggen en toepassen op ons specifieke scenario. AI als assistent werkt; AI als vervanger van begrip werkt niet.

---

## Conclusie

HealthBridge begon als een kwetsbare applicatie op papier en eindigde als een volledig gedocumenteerde, live gedemonstreerde aanvalsketen op een draaiende Azure-omgeving — gedetecteerd door een geautomatiseerde pipeline en een SIEM. De combinatie van red team (aanval), blue team (detectie) en DevSecOps (preventie) illustreert dat security geen losse activiteit is maar een doorlopend proces dat begint bij de eerste regel code.

De belangrijkste les: **één ontbrekende `HttpOnly`-flag plus één `| safe`-filter in een Jinja2-template volstaan om een zorgverlener zijn sessie af te nemen zonder ooit zijn wachtwoord te kennen.** Kleine configuratiefouten hebben grote gevolgen — en ze worden gevonden door automatisering, niet door handmatige review.
