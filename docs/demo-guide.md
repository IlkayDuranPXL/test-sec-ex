# Demo-gids — HealthBridge Security Assessment
**Team:** Burak, Ilkay, Ferre  
**Vak:** Security Expert — 3e Bachelor SNB, PXL  
**Azure app:** https://healthbridge-lab-app.azurewebsites.net  
**Presentatieduur:** ±20 min + 10 min vragen

---

## Taakverdeling presentatie

| Persoon | Blok | Onderwerp | Tijd |
|---------|------|-----------|------|
| **Ilkay** | 1 | Architectuur + Threat Model + CTI | 6 min |
| **Burak** | 2 | Live aanvallen — XSS session capture → RCE → session forgery (admin-overname) | 7 min |
| **Ferre** | 3 | DevSecOps pipeline + IaC scan + Remediatie | 7 min |
| — | Demo | Live demo (ingebouwd in Blok 2 en 3) | — |

---

## Blok 1 — Architectuur, Threat Model en CTI (Ilkay, 6 min)

### Wat tonen
Open `docs/threat-model.md` en `docs/cti-report.md` naast het architectuurschema.

### Script

**Architectuur (2 min)**
> "HealthBridge NV is een fictief Belgisch zorgbedrijf. De app draait volledig in Azure: een Flask-webapplicatie op App Service, een SQL-database, een Key Vault voor secrets, en Microsoft Sentinel voor monitoring. We hebben twee intentionele fouten ingebouwd — de Managed Identity heeft Contributor op de volledige resource group, en de Flask-applicatie heeft kwetsbare code. Dat is ons aanvalsscenario."

Wijs aan in de architectuurschema: App Service, Key Vault, Managed Identity, Sentinel.

**Threat Model — STRIDE (2 min)**
> "We hebben een STRIDE-analyse gedaan op de volledige architectuur. De meest kritieke bevindingen zijn een command injection in het portaal — CVSS 9.8 — en cross-site scripting waarmee we een sessie overnemen zonder wachtwoord — CVSS 8.8. We noemen dit aanvalsscenario PHANTOM-MED."

Toon de CVSS-tabel uit `threat-model.md`.

**CTI-koppeling (2 min)**
> "PHANTOM-MED is niet verzonnen. We hebben de aanvalsketen gemodelleerd naar de ALPHV/BlackCat-groep, die in februari 2024 Change Healthcare aanviel — de grootste healthcare-breach ooit. 6 terabyte patiëntdata gestolen. CISA heeft er een advisory over uitgebracht. De TTP's die ALPHV gebruikte — phishing voor initiële toegang, cloud credential misbruik, data-exfiltratie — zijn exact de technieken die wij in ons lab implementeren."

Toon de TTP-mapping tabel uit `docs/cti-report.md` sectie 3.

---

## Blok 2 — Live aanvallen (Burak, 7 min)

**Open:** https://healthbridge-lab-app.azurewebsites.net

### 2a — Normale login + de website (30 sec)
Toon de publieke site (home, over-ons, onze-team, contact). Login met `admin` / `admin123`. App werkt normaal. Logout.

### 2b — Scan-bevinding tonen (30 sec)
Open het OWASP ZAP-rapport (`red-team/scanning/`): **Cross Site Scripting (Reflected)** op de `msg`-parameter van de loginpagina.
> "De DAST-scan vond een reflected XSS op de loginpagina. Dat wordt ons toegangspunt."

### 2c — XSS session capture (MitM op de app-laag) (2.5 min)
Start de catcher die wacht op een echte login:
```bash
cd red-team/tools
python live_capture.py --url http://localhost:8080 --vector reflected
```
> "Het script bouwt een geprepareerde login-link met de XSS-payload en wacht. Stuur die link naar het slachtoffer."

Open de geprinte link in een incognitovenster en log in als `dr.peeters` / `Peeters!456`.
> "Op het moment dat het slachtoffer inlogt, leest de payload `document.cookie` uit — de cookie heeft geen HttpOnly — en stuurt de session token naar ons. Het script neemt de sessie automatisch over: we zijn ingelogd als dr.peeters, zonder zijn wachtwoord ooit te zien. Dit is dezelfde TTP als een MitM die een sessiecookie afvangt — MITRE T1539."

### 2d — Command injection → RCE → de app key catchen (2 min)
Met de buitgemaakte sessie gaan we naar de "Systeemdiagnose" (`/diagnostics`) en vullen in het Host-veld in:
- `&& ls` → toont alle bestanden op de server
- `&& cat app.py` → toont **`app.secret_key = 'healthbridge2024'`**
> "De diagnosepagina plakt onze invoer rechtstreeks in een shell-commando — dat is remote code execution (CWE-78, CVSS 9.8). We lezen de broncode uit en vinden het **hardcoded session-secret**."

### 2e — FINALE: session forgery met het secret (1.5 min)
```bash
python session_demo.py --secret healthbridge2024 --user admin --url https://healthbridge-lab-app.azurewebsites.net
```
> "Flask-sessies zijn slechts HMAC-gesigneerde cookies. Met het gevonden secret forgen we zelf een geldige **admin-cookie** — zonder wachtwoord en zonder een sessie te stelen. We plakken die in de browser en zijn admin. Dit is OWASP A02 / CWE-798: wie het secret kent, bezit élke sessie."

> **Opmerking:** de app bewaart wachtwoorden als ongezouten MD5 (CWE-916) en de command injection laat ook de volledige users-tabel dumpen — beide blijven als bevinding in het rapport, maar de demo stopt bewust bij de admin-overname.

---

## Blok 3 — DevSecOps pipeline + Remediatie (Ferre, 7 min)

**Wat tonen:** GitHub → repo `test-sec-ex` → tab Actions → meest recente run

### Pipeline-overzicht (1 min)
> "Bij elke push naar main draait automatisch onze security pipeline. Er zijn 5 jobs: secrets scanning, SAST, container scan, IaC scan en DAST. Als één ervan faalt, blokkeert de security gate deployment naar Azure."

### Job 1 — Gitleaks (1 min)
Rood. Klik op de job → toon de output.  
> "Gitleaks scant de volledige git-history op hardcoded secrets. Het vindt `secret_key = 'healthbridge2024'` op app.py regel 16. Dit is exact het secret dat Burak net gebruikte voor session forgery."

### Job 2 — Semgrep (1 min)
Rood. Toon de findings:  
- `dangerous-subprocess-use` (shell=True met gebruikersinvoer) op `/diagnostics` — CWE-78
- `hardcoded-flask-secret` op `app.py` — CWE-798
- `template-autoescape-off` / `| safe` met gebruikersinvoer — CWE-79
> "Semgrep analyseert de broncode statisch. Het herkent `subprocess(..., shell=True)` met gebruikersinvoer en het hardcoded secret, en markeert ze als blokkerende bevindingen."

### Job 3 — Trivy (30 sec)
Groen.  
> "Trivy scant de Python-dependencies op CVEs. Geen HIGH of CRITICAL — onze libraries zijn up-to-date. Dit is SCA: Software Composition Analysis."

### Job 4 — Checkov IaC scan (1.5 min)
Rood of resultaten tonen.  
> "Checkov scant onze Bicep-infrastructuurcode — nog vóór deployment. Het vindt dat Key Vault geen soft delete heeft, en dat HTTPS-only niet verplicht is op de App Service. Dit is infrastructure-as-code security: fouten in de cloudomgeving worden automatisch gevonden in de code, niet pas na een incident."

### Job 5 — OWASP ZAP DAST (1 min)
Rood.  
> "ZAP start de app op en doet een actieve aanvalsscan — zoals een pentester. Het vindt de reflected XSS op de loginpagina via echte HTTP-requests. Dit is DAST: de draaiende app testen, niet alleen de code."

### Security gate (30 sec)
Rood — toon de output: "GEBLOKKEERD".  
> "Geen enkele job is groen — deployment is onmogelijk. Dit is shift-left security: problemen worden gevonden vóór ze in productie komen."

### Remediatie-demo (1 min)
Open `docs/remediatie-rapport.md`.  
> "In het remediatierapport staat de fix voor elke bevinding. Voor de command injection: geen shell, maar een argumentlijst met allowlist. Voor XSS: verwijder `| safe` en zet een CSP-header. Voor de cookie: HttpOnly + Secure. Voor de session secret: naar Key Vault. Voor de hashing: bcrypt met salt. Als we die pushes doen, gaan Semgrep, ZAP en Gitleaks groen — security gate: deployment toegestaan."

---

## Verwachte vragen en antwoorden

| Vraag | Antwoord |
|-------|----------|
| Waarom noemen jullie dit een MitM? | De klassieke MitM zit op het netwerk en vangt een sessiecookie af. Wij bereiken exact hetzelfde doel — sessieovername zonder wachtwoord — op de applicatie-laag via XSS. Bovendien reist de cookie over HTTP in het lab in plaintext, dus hij is ook met Wireshark af te luisteren. Zelfde eindresultaat: MITRE T1539. |
| Waarom is XSS nog steeds een probleem? | OWASP A03 (Injection, incl. XSS) staat al 20 jaar in de top. Het ontbreken van output-escaping en een `| safe` in de template is een klassieke developer-fout, ook in 2026. |
| Wat is het verschil tussen SAST en DAST? | SAST (Semgrep) analyseert broncode — snel, geen draaiende app nodig, maar mist runtime-context. DAST (ZAP) valt de draaiende app aan — vindt runtime-kwetsbaarheden, maar heeft toegang tot de app nodig. Beide zijn complementair. |
| Waarom is command injection zo kritiek? | Het geeft remote code execution: we voeren willekeurige commando's uit op de server. Daarmee lazen we de volledige database uit — maar net zo goed konden we bestanden lezen of de Managed Identity-token stelen. Vandaar CVSS 9.8. |
| Waarom zijn de MD5-hashes zo snel gekraakt? | Ongezouten MD5 is een snelle hash zonder salt: dezelfde input geeft altijd dezelfde output, dus een woordenlijst volstaat (`hashcat -m 0`). bcrypt/Argon2 met salt maken dit praktisch onhaalbaar. |
| Hoe werkt Flask session forgery precies? | Flask-sessies zijn gesigneerde cookies met HMAC. Met het secret_key kan iedereen geldige cookies aanmaken. Vergelijk het met een nep-toegangsbadge met het gestolen stempel. |
| Wat doet Sentinel in jullie setup? | Sentinel verzamelt logs van alle Azure-resources. Onze 10 KQL-regels detecteren de ALPHV/BlackCat TTP's: phishing-tokens, impossible travel, bulk Key Vault access, en XSS/command-injection-patronen op de app-laag. Van alert tot geautomatiseerde containment via `containment.ps1`. |
| Is jullie CTI gebaseerd op echte data? | Ja — de ALPHV/BlackCat TTP's zijn gedocumenteerd in CISA Advisory AA24-060A en MITRE ATT&CK G1006. Wij hebben die TTP's gebruikt als model voor ons aanvalsscenario. |
| Wat is de CVSS-score van de command injection? | 9.8 — maximaal voor netwerk-toegankelijke kwetsbaarheid met volledige impact op confidentiality, integrity en availability. |

---

## Checklist voor de dag zelf

- [ ] App draait lokaal (`docker compose up -d`, http://localhost:8080) of op Azure
- [ ] `pip install -r red-team/tools/requirements.txt` gedaan
- [ ] Twee browservensters klaar (1 aanvaller-terminal, 1 incognito-slachtoffer)
- [ ] OWASP ZAP-rapport open (reflected XSS-bevinding zichtbaar)
- [ ] GitHub Actions pipeline-run staat klaar (meest recente run rood)
- [ ] `docs/cti-report.md` en `docs/remediatie-rapport.md` open in browser
- [ ] Sentinel Logs open in Azure Portal met de werkende KQL-query klaar
