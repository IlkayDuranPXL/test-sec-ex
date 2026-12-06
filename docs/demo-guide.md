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
| **Burak** | 2 | Live aanvallen — SQL injection + Session Forgery | 7 min |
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
> "We hebben een STRIDE-analyse gedaan op de volledige architectuur. De twee meest kritieke bevindingen zijn SQL injection op de login-pagina — CVSS 9.8 — en een hardcoded session secret — CVSS 8.1. We noemen dit aanvalsscenario PHANTOM-MED."

Toon de CVSS-tabel uit `threat-model.md`.

**CTI-koppeling (2 min)**
> "PHANTOM-MED is niet verzonnen. We hebben de aanvalsketen gemodelleerd naar de ALPHV/BlackCat-groep, die in februari 2024 Change Healthcare aanviel — de grootste healthcare-breach ooit. 6 terabyte patiëntdata gestolen. CISA heeft er een advisory over uitgebracht. De TTP's die ALPHV gebruikte — phishing voor initiële toegang, cloud credential misbruik, data-exfiltratie — zijn exact de technieken die wij in ons lab implementeren."

Toon de TTP-mapping tabel uit `docs/cti-report.md` sectie 3.

---

## Blok 2 — Live aanvallen (Burak, 7 min)

**Open:** https://healthbridge-lab-app.azurewebsites.net

### 2a — Normale login (30 sec)
Login met `admin` / `admin123`. App werkt normaal. Logout.

### 2b — SQL Injection: login bypass (2 min)
- **Username:** `' OR '1'='1' --`  
- **Password:** `iets`

> "De SQL-query die de code genereert wordt: `SELECT * FROM users WHERE username = '' OR '1'='1' --`. Die comment-syntax schakelt de wachtwoordcheck uit. '1'='1' is altijd true. We zijn ingelogd zonder enig wachtwoord."

Toon de query uit `app.py:69` in de code.

### 2c — Data dump (1 min)
Zoekpagina → zoek op: `' OR '1'='1`  
> "Alle patiëntrecords zijn zichtbaar — naam, geboortedatum, diagnose."

### 2d — Gebruikerstabel leaken (30 sec)
Zoek: `' UNION SELECT username,password,3,4,5 FROM users--`  
> "Via UNION SELECT combineren we onze query met de users-tabel. Alle wachtwoorden in plaintext."

### 2e — Flask Session Forgery (3 min)

> "De pipeline heeft ook een hardcoded session secret gevonden: `healthbridge2024`. Dat klinkt onschuldig — maar dat geeft een aanvaller volledige controle over alle sessies."

**Stap 1:** Log in normaal als `dr.peeters` / `Peeters!456`. Kopieer de `session`-cookie uit DevTools (Application → Cookies).

**Stap 2:** Open terminal:
```bash
pip install flask-unsign
flask-unsign --decode --cookie '<geplakte_cookie>'
# Output: {"user": "dr.peeters", "_fresh": true}
```
> "Je ziet de inhoud van de sessie — gewoon leesbare JSON."

**Stap 3:**
```bash
flask-unsign --sign --secret 'healthbridge2024' --cookie '{"user": "admin", "_fresh": true}'
# Output: eyJfdXNlciI6ICJhZG1pbiJ9...
```
> "We signeren een nieuwe cookie die zegt dat we admin zijn — met het gestolen secret."

**Stap 4:** Plak de geforgede cookie in DevTools → refresh.  
> "Ingelogd als admin — zonder ooit het admin-wachtwoord te kennen. Dit is de directe impact van een hardcoded secret_key. Dat is OWASP A02 — Cryptographic Failures."

---

## Blok 3 — DevSecOps pipeline + Remediatie (Ferre, 7 min)

**Wat tonen:** GitHub → repo `test-sec-ex` → tab Actions → meest recente run

### Pipeline-overzicht (1 min)
> "Bij elke push naar main draait automatisch onze security pipeline. Er zijn 5 jobs: secrets scanning, SAST, container scan, IaC scan en DAST. Als één ervan faalt, blokkeert de security gate deployment naar Azure."

### Job 1 — Gitleaks (1 min)
Rood. Klik op de job → toon de output.  
> "Gitleaks scant de volledige git-history op hardcoded secrets. Het vindt `secret_key = 'healthbridge2024'` op app.py regel 16. Dit is exact het secret dat Burak net gebruikte voor session forgery."

### Job 2 — Semgrep (1 min)
Rood. Toon de 2 findings:  
- `sql-injection-fstring` op `app.py:69` — CWE-89
- `hardcoded-flask-secret` op `app.py:16` — CWE-798
> "Semgrep analyseert de broncode statisch. Het herkent het patroon van een f-string in een SQL-query en markeert het als blokkerende bevinding."

### Job 3 — Trivy (30 sec)
Groen.  
> "Trivy scant de Python-dependencies op CVEs. Geen HIGH of CRITICAL — onze libraries zijn up-to-date. Dit is SCA: Software Composition Analysis."

### Job 4 — Checkov IaC scan (1.5 min)
Rood of resultaten tonen.  
> "Checkov scant onze Bicep-infrastructuurcode — nog vóór deployment. Het vindt dat Key Vault geen soft delete heeft, en dat HTTPS-only niet verplicht is op de App Service. Dit is infrastructure-as-code security: fouten in de cloudomgeving worden automatisch gevonden in de code, niet pas na een incident."

### Job 5 — OWASP ZAP DAST (1 min)
Rood.  
> "ZAP start de app op en doet een actieve aanvalsscan — zoals een pentester. Het vindt de SQL injection via echte HTTP-requests. Dit is DAST: de draaiende app testen, niet alleen de code."

### Security gate (30 sec)
Rood — toon de output: "GEBLOKKEERD".  
> "Geen enkele job is groen — deployment is onmogelijk. Dit is shift-left security: problemen worden gevonden vóór ze in productie komen."

### Remediatie-demo (1 min)
Open `docs/remediatie-rapport.md`.  
> "In het remediatierapport staat de fix voor elke bevinding. Voor SQL injection: vervang de f-string door een geparametriseerde query — één regel code. Als we die push doen, gaan Semgrep en ZAP groen. Voor de session secret: verplaats die naar een environment variable die Azure Key Vault injecteert. Dan gaan Gitleaks en Semgrep ook groen. Security gate: deployment toegestaan."

---

## Verwachte vragen en antwoorden

| Vraag | Antwoord |
|-------|----------|
| Waarom is SQL injection nog steeds een probleem? | OWASP A03 staat al 20 jaar op #3. String concatenatie i.p.v. parameterized queries is een klassieke developer-fout, ook in 2026. |
| Wat is het verschil tussen SAST en DAST? | SAST (Semgrep) analyseert broncode — snel, geen draaiende app nodig, maar mist runtime-context. DAST (ZAP) valt de draaiende app aan — vindt runtime-kwetsbaarheden, maar heeft toegang tot de app nodig. Beide zijn complementair. |
| Hoe werkt Flask session forgery precies? | Flask-sessies zijn gesigneerde cookies met HMAC-SHA1. Met het secret_key kan iedereen geldige cookies aanmaken. Vergelijk het met een nep-toegangsbadge met het gestolen stempel. |
| Wat had Checkov voorkomen in productie? | De Key Vault had geen soft delete — één commando van een aanvaller en alle secrets zijn permanent weg. Checkov vindt dit in de code vóór deployment. |
| Wat doet Sentinel in jullie setup? | Sentinel verzamelt logs van alle Azure-resources. Onze 9 KQL-regels detecteren de ALPHV/BlackCat TTP's: phishing-tokens, impossible travel, bulk Key Vault access, SQL-injectiepatronen. Van alert tot geautomatiseerde containment via `containment.ps1`. |
| Is jullie CTI gebaseerd op echte data? | Ja — de ALPHV/BlackCat TTP's zijn gedocumenteerd in CISA Advisory AA24-060A en MITRE ATT&CK G1006. Wij hebben die TTP's gebruikt als model voor ons aanvalsscenario. |
| Wat is de CVSS-score van SQL injection hier? | 9.8 — maximaal voor netwerk-toegankelijke kwetsbaarheid zonder authenticatievereiste, met hoge impact op confidentiality, integrity en availability. |

---

## Checklist voor de dag zelf

- [ ] App draait op https://healthbridge-lab-app.azurewebsites.net
- [ ] `flask-unsign` geïnstalleerd (`pip install flask-unsign`)
- [ ] Session cookie klaarliggen (of live kopiëren tijdens demo)
- [ ] GitHub Actions pipeline-run staat klaar (meest recente run rood)
- [ ] `docs/cti-report.md` open in browser
- [ ] `docs/remediatie-rapport.md` open in browser
- [ ] Sentinel Logs open in Azure Portal met de werkende KQL-query klaar
