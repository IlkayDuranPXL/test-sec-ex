# Eindrapport — HealthBridge Security Assessment

**Vak:** Security Expert — 3e Bachelor Systeem- & Netwerkbeheer, PXL Hogeschool
**Team:** Burak, Ilkay, Ferre
**Datum:** december 2026
**Repository:** `https://github.com/IlkayDuranPXL/test-sec-ex`
**Video-opname:** `https://<link>`  _(invullen vóór indiening)_
**Classificatie:** TLP:WHITE — intern lab, publiek deelbaar

---

## 1. Managementsamenvatting

HealthBridge NV is een fictief Belgisch zorgbedrijf met een online patiëntenportaal
dat volledig in Microsoft Azure draait. In dit project voeren we een volledig
security-assessment uit op dit portaal: we bouwen een bewust kwetsbare applicatie,
tonen een realistische aanvalsketen, en zetten daar een complete verdedigingslijn
tegenover — een DevSecOps-pipeline, Microsoft Sentinel-detectie en een incident-
responseproces.

Het aanvalsscenario heet **PHANTOM-MED** en is gemodelleerd naar de gedocumenteerde
werkwijze van de ransomwaregroep **ALPHV/BlackCat**, die in 2024 de Amerikaanse
zorgverlener Change Healthcare trof. De rode draad is **diefstal van sessiemateriaal**
(MITRE ATT&CK **T1539**): wat op het netwerk een man-in-the-middle doet, bereiken wij
op de **applicatie-laag** via cross-site scripting.

De aanvalsketen die we end-to-end demonstreren:

1. **Cross-site scripting** op de loginpagina onderschept de **session token** van een
   inloggende zorgverlener → sessieovername **zonder wachtwoord**.
2. Met die sessie misbruiken we een **command injection** in het portaal → **remote
   code execution** → we lezen de broncode uit en vinden het **hardcoded session-secret**.
3. Met dat secret **forgen** we zelf een geldige **admin-sessie** → volledige
   accountovername, zonder ooit een wachtwoord.

Als bijkomende risico's documenteren we de **ongezouten MD5**-wachtwoordopslag (via de RCE
dumpbaar en offline kraakbaar) en een cloud-pivot via een over-privileged **Managed
Identity** naar Key Vault — beide uitgewerkt in het CTI- en remediatie-rapport, buiten de
hands-on demo.

Alle bevindingen worden automatisch gedetecteerd door de pipeline en/of Sentinel, en
voor elke kwetsbaarheid leveren we een concrete remediatie.

---

## 2. Scope en scenario

| Item | Waarde |
|------|--------|
| In scope | HealthBridge webapplicatie (Flask) + Azure-infrastructuur van het lab |
| Buiten scope | Productiesystemen, echte patiëntgegevens, externe partijen |
| Autorisatie | Eigen, gecontroleerde labomgeving — alle data is fictief |
| Rollen | Red team (aanval), Blue team (detectie/respons), DevSecOps (pipeline) |

Het portaal is een geloofwaardige zorgwebsite met publieke pagina's (home, over ons,
team, contact), een loginpagina en een afgeschermd portaal (dashboard, patiënten,
afspraken, berichten, mededeling, systeemdiagnose). Alle patiënt-, afspraak- en
rapportgegevens zijn verzonnen.

![HealthBridge homepagina](afbeeldingen/01-website-home.png)
*Figuur 1 — Homepagina van het HealthBridge-patiëntenportaal*

![Dashboard na login als dr.peeters](afbeeldingen/02-dashboard.png)
*Figuur 2 — Dashboard na inloggen als dr.peeters*

![Azure resource group](afbeeldingen/15-azure-resources.png)
*Figuur 3 — Azure Portal: resource group `healthbridge-lab-rg` met alle gecreëerde resources*

---

## 3. Infrastructuur en architectuur

De volledige schema's (infrastructuur, applicatie-architectuur en aanvalsstroom) staan
in [`docs/schemas/README.md`](../schemas/README.md) als Mermaid-diagrammen.

**Infrastructuur (Azure):**

```
[Browser] ──HTTPS──► [App Service: Flask]
                          │  (System-assigned Managed Identity)
             ┌────────────┼─────────────┐
        [Key Vault]  [Azure SQL]   [Storage Account]
                          │
                 [Log Analytics] ──► [Microsoft Sentinel + Workbook]
```

**Deployment:** Infrastructure-as-Code met **Bicep** (`infrastructure/bicep/`):
App Service, Azure SQL, Key Vault, Storage, Log Analytics en Sentinel. Secrets worden
via Managed Identity uit Key Vault gehaald; lokaal draait de app op SQLite (Docker,
poort 8080).

**Trust boundaries:** internet → App Service (publiek), App Service → Key Vault/SQL
(identity-gebaseerd), Azure control plane (RBAC). De twee intentionele zwakke plekken
liggen op de grens App Service → cloud (over-privileged Managed Identity) en in de
applicatie zelf (zie §5).

---

## 4. Cyber Threat Intelligence

Het volledige CTI-rapport staat in [`docs/cti-report.md`](../cti-report.md).

- **Dreigingsactor:** ALPHV/BlackCat (MITRE ATT&CK **G1006**), een RaaS-groep die zich
  richt op de zorgsector.
- **Referentiecasus:** Change Healthcare (februari 2024), gedocumenteerd in
  **CISA AA24-060A** — initiële toegang via gestolen/afgevangen authenticatie, diefstal
  van 6 TB patiëntdata.
- **Toepassing:** onze aanvalsketen hergebruikt dezelfde TTP's — phishing/AiTM voor
  sessie- en credentialdiefstal, cloud credential-misbruik en data-exfiltratie — vertaald
  naar een reproduceerbaar lab.

---

## 5. Kwetsbaarheden (OWASP Top 10)

| ID | Kwetsbaarheid | Locatie | OWASP / CWE | CVSS |
|----|---------------|---------|-------------|------|
| V1 | Command injection / RCE | `/diagnostics` (`subprocess(shell=True)`) | A03 / CWE-78 | 9.8 |
| V2 | Reflected XSS | `/login?msg=` | A03 / CWE-79 | 8.8 |
| V3 | Stored XSS | `/notes`, `/announcement` (banner) | A03 / CWE-79 | 8.8 |
| V4 | Session-cookie zonder HttpOnly | `SESSION_COOKIE_HTTPONLY=False` | A05 / CWE-1004 | 6.5 |
| V5 | Hardcoded session secret | `secret_key='healthbridge2024'` | A02 / CWE-798 | 7.5 |
| V6 | Zwakke wachtwoord-hashing (ongezouten MD5) | `init_db.sql` | A02 / CWE-916 | 7.5 |
| V7 | Over-privileged Managed Identity | `main.bicep` (Contributor op RG) | — / T1078.004 | 8.8 |

De volledige STRIDE-analyse met maatregelen staat in
[`docs/threat-model.md`](../threat-model.md).

---

## 6. De aanvalsketen (technische demo)

Alle offensieve tooling staat in `red-team/tools/` en is in Python geschreven.
Uitgebreide uitleg: [`red-team/tools/MITM_DEMO.md`](../../red-team/tools/MITM_DEMO.md).

### Stap 0 — Verkenning via vulnerability scan
Een **OWASP ZAP**-scan (`red-team/scanning/README.md`) meldt **Cross Site Scripting
(Reflected)** op de `msg`-parameter van de loginpagina. SQL Injection staat op **PASS**.
Deze bevinding is het startpunt van de aanval.

### Stap 1 — Session capture via XSS (MitM op de app-laag)
`live_capture.py` bouwt een geprepareerde login-link
(`/login?msg=<payload>`) en start een cookie-catcher die **wacht** tot een slachtoffer
inlogt. De payload leest bij het inloggen `document.cookie` (mogelijk doordat **HttpOnly
ontbreekt**, V4) en stuurt **uitsluitend de session-cookie** naar de aanvaller — nooit
het wachtwoord. Het script neemt de sessie automatisch over.

```bash
python live_capture.py --url http://localhost:8080 --vector reflected
```
> Resultaat: `COOKIE OPGEVANGEN … SESSIE OVERGENOMEN — ingelogd als 'dr.peeters' zonder wachtwoord.`

![XSS cookie capture terminal output](afbeeldingen/06-cookie-capture.png)
*Figuur 4 — `live_capture.py`: sessiecookie van dr.peeters onderschept via reflected XSS*

![Cookie in browser DevTools](afbeeldingen/07-cookie-devtools.png)
*Figuur 5 — Browser DevTools: sessiecookie zichtbaar via `document.cookie` (geen HttpOnly)*

MITRE: **T1539** (Steal Web Session Cookie), **T1550.004** (Web Session Cookie),
**T1059.007** (JavaScript).

### Stap 2 — Command injection → source disclosure
Met de buitgemaakte sessie opent de aanvaller de "Systeemdiagnose"-pagina
(`/diagnostics`). De invoer wordt rechtstreeks in een shell-commando geplakt
(`getent hosts <invoer>`); een geïnjecteerd tweede commando levert remote code
execution. Zo wordt de broncode uitgelezen:

- `&& ls` → alle bestanden op de server
- `&& cat app.py` → **`app.secret_key = 'healthbridge2024'`** (hardcoded secret, V5)

![Command injection toont app.py met secret](afbeeldingen/08-command-injection-secret.png)
*Figuur 6 — Command injection op `/diagnostics`: `secret_key = 'healthbridge2024'` zichtbaar in de output*

MITRE: **T1190** (Exploit Public-Facing App), **T1059** (Command Interpreter).

> **Bijkomende bevinding:** dezelfde RCE laat ook de volledige `users`-tabel dumpen; de
> wachtwoorden staan als **ongezouten MD5** (V6) en zijn offline kraakbaar
> (`hashcat -m 0`, T1555 / T1110.002). Dit is in de demo niet uitgevoerd, maar blijft als
> risico opgenomen in het remediatie-rapport.

### Stap 3 (finale) — Session forgery via het hardcoded secret
Flask-sessies zijn slechts HMAC-gesigneerde cookies. `session_demo.py` signeert met het
in stap 2 gevonden secret (V5) een geldige **admin**-cookie, **zonder** wachtwoord en
**zonder** eerst een sessie te stelen.

```bash
python session_demo.py --secret healthbridge2024 --user admin --url https://healthbridge-lab-app.azurewebsites.net
```
> Resultaat: `SESSIE VERVALST — ingelogd als 'admin' zonder wachtwoord.`

![Session forgery terminal](afbeeldingen/09-session-forgery.png)
*Figuur 7 — `session_demo.py`: admin-sessiecookie gegenereerd met het gestolen secret*

![Admin dashboard na sessie-injectie](afbeeldingen/10-admin-overname.png)
*Figuur 8 — Admin-dashboard na sessie-injectie: volledige accountovername zonder wachtwoord*

MITRE: **T1078** (Valid Accounts); impact van **CWE-798** (OWASP A02). Wie het secret kent,
bezit elke sessie — de volledige accountovername.

### Cloud-context (gemodelleerd, niet gedemonstreerd)
Het bredere PHANTOM-MED-scenario beschrijft een vervolgpivot naar de cloud: met RCE op de
server is het `IDENTITY_ENDPOINT` bereikbaar en geeft het over-privileged Managed
Identity-token (V7) toegang tot Key Vault en de SQL-connection-string. Deze stap is
uitgewerkt in het [CTI-rapport](../cti-report.md) en afgedekt door Sentinel-detecties
(T1552.005, T1078.004); hij valt buiten de hands-on demo.

**Gedemonstreerde kill-chain:** XSS → sessieovername → RCE → source disclosure →
session forgery → **admin-overname**.

---

## 7. DevSecOps-pipeline (shift-left)

GitHub Actions (`.github/workflows/security-pipeline.yml`) draait bij elke push vijf
security-gates:

| Job | Tool | Laag | Vindt |
|-----|------|------|-------|
| 1 | **Gitleaks** | Secrets | hardcoded `secret_key` (V5) |
| 2 | **Semgrep** | SAST | command injection (V1), `\| safe`-XSS (V2/V3), HttpOnly-uit (V4), hardcoded secret (V5) |
| 3 | **Trivy** | SCA/container | CVE's in dependencies/image |
| 4 | **OWASP ZAP** | DAST | reflected XSS op `/login` (V2) |
| 5 | **Checkov** | IaC | Bicep-misconfiguraties (Key Vault soft delete, HTTPS-only) |

Bij een HIGH/CRITICAL bevinding blokkeert de **security gate** de deployment. Dit toont
de DevSecOps-cyclus: **detecteer → blokkeer → fix → herbevestig**.

![GitHub Actions pipeline overzicht](afbeeldingen/14-pipeline.png)
*Figuur 9 — GitHub Actions pipeline: Gitleaks ❌, Semgrep ❌, OWASP ZAP ❌ → Security Gate blokkeert deployment*

![OWASP ZAP Cookie No HttpOnly bevinding](afbeeldingen/05-zap-bevinding.png)
*Figuur 10 — OWASP ZAP: `Cookie No HttpOnly Flag` (CWE-1004) op `/forgot-password`*

![OWASP ZAP volledige alerts](afbeeldingen/05b-zap-overzicht.png)
*Figuur 11 — OWASP ZAP: overzicht van alle 12 WARN-NEW alerts*

---

## 8. Detectie — Microsoft Sentinel

`blue-team/sentinel/kql-rules/` bevat 10 KQL-detectieregels gemapt op MITRE ATT&CK, van
AiTM-phishing tot exfiltratie. Specifiek voor dit scenario:

- **Regel 09 — Web-app injection:** detecteert XSS-payloads (`<script`, `document.cookie`,
  `onerror=`) en command-injection-patronen (`;python`, `&&`, `$(`) in HTTP-logs
  (**T1190 / T1059 / T1539**).
- **Regel 01/02/07/08:** AiTM-sign-in, impossible travel, bulk Key Vault-toegang en Logic
  App-exfiltratie dekken de cloud-fase.

Een **workbook** visualiseert de alerts; detecties koppelen naar de incident-respons.

![Microsoft Sentinel SECURITY_EVENT logs](afbeeldingen/13-sentinel-alert.png)
*Figuur 12 — Microsoft Sentinel: SECURITY_EVENT logs — `admin_access`, `diagnostics_exec` gedetecteerd*

![Microsoft Sentinel XSS detectie](afbeeldingen/13b-sentinel-xss-detectie.png)
*Figuur 13 — Microsoft Sentinel: XSS-payload in HTTP-logs (`<script`, `document.cookie`) gedetecteerd op `/login`*

---

## 9. Incident Response (NIST SP 800-61r2)

`blue-team/incident-response/` bevat een playbook over de 6 NIST-fasen (voorbereiding →
detectie → containment → eradicatie → herstel → lessons learned), een geautomatiseerd
containment-script (`containment.ps1`) en een recovery-checklist. Kerntaken bij dit
scenario: sessies invalideren en `secret_key` roteren, XSS/command-injection patchen,
Managed Identity-rechten terugbrengen en Key Vault-secrets roteren.

---

## 10. Remediatie

Samenvatting (volledig in [`docs/remediatie-rapport.md`](../remediatie-rapport.md)):

| Kwetsbaarheid | Fix |
|---------------|-----|
| Command injection | Geen shell: `subprocess.run([...])` + input-allowlist |
| XSS (reflected/stored) | `\| safe` verwijderen (Jinja-autoescaping) + Content-Security-Policy |
| Cookie zonder HttpOnly | `SESSION_COOKIE_HTTPONLY/SECURE/SAMESITE` |
| Hardcoded secret | secret uit Key Vault/env var |
| Zwakke hashing | bcrypt/Argon2 met salt |
| Over-privileged identity | least-privilege RBAC (Reader + data-rollen) |

---

## 11. Frameworks en standaarden

| Framework | Toepassing |
|-----------|-----------|
| **OWASP Top 10 (2021)** | A02, A03, A05 bewust ingebouwd, gedetecteerd en geremedieerd |
| **MITRE ATT&CK** | volledige kill-chain gemapt (T1539, T1550.004, T1059, T1110.002, T1552.005, T1078.004, …) |
| **NIST SP 800-61r2** | incident-responseproces (6 fasen) |
| **STRIDE** | threat modeling van app + infrastructuur |
| **ISO 27001** | controlemapping in [`docs/iso27001-mapping.md`](../iso27001-mapping.md) |
| **CIS Benchmarks** | referentie voor Azure-hardening |

---

## 12. Lessons learned

- **XSS is onderschat.** Eén ontbrekende `HttpOnly` plus één `| safe` volstaat om een
  sessie over te nemen zonder wachtwoord — identiek aan een netwerk-MitM.
- **Diepteverdediging telt.** Geen enkele van onze bevindingen is op zich catastrofaal;
  ze worden het in combinatie (XSS + geen HttpOnly + command injection + zwakke hashing).
- **Shift-left werkt.** Elke app-kwetsbaarheid wordt vóór deployment gevonden door de
  pipeline; detectie in productie (Sentinel) is het vangnet, niet de eerste lijn.
- **Scope-discipline.** Onze payload exfiltreert bewust alleen de cookie, geen
  wachtwoorden — het aantonen van de kwetsbaarheid, niet het maximaliseren van schade.

---

## 13. Aanbevelingen

1. Autoescaping afdwingen en een strikte Content-Security-Policy uitrollen.
2. Alle gebruikersinvoer naar systeemcommando's verbieden; waar nodig een strikte allowlist.
3. Wachtwoorden met bcrypt/Argon2 + salt opslaan; MFA invoeren.
4. Secrets uitsluitend in Key Vault; secret rotation elke 90 dagen.
5. Least-privilege RBAC voor Managed Identities; PIM voor adminrollen.
6. Security-gates verplicht in CI/CD; Sentinel-alerts koppelen aan een responseplan.

---

## 14. Reflectie

Zie [`docs/reflectie.md`](../reflectie.md) voor de technische keuzes, de bewuste pivot van
SQL injection naar session-diefstal en de teamverdeling.

---

## Bijlagen

- **A. Screenshots:** `docs/rapport/afbeeldingen/` — 13 afbeeldingen opgenomen als Figuren 1–13 in dit rapport:
  homepagina, dashboard, Azure resources, XSS cookie-vangst (live_capture.py),
  cookie DevTools, command injection (secret), session forgery, admin-overname,
  ZAP bevinding, ZAP overzicht, pipeline-run, Sentinel SECURITY_EVENT logs, Sentinel XSS-detectie.
- **B. Schema's:** `docs/schemas/README.md`
- **C. Reproductie:** `red-team/tools/MITM_DEMO.md` + `docs/opname-draaiboek.md`
- **D. AI-log:** `docs/ai-log.md`
- **E. Opname-draaiboek:** `docs/opname-draaiboek.md`
