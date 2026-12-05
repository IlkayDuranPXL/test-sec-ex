# Demo-gids — HealthBridge Security Assessment
**Team:** Burak, Ilkay, Ferre  
**Vak:** Security Expert — 3e Bachelor SNB, PXL  
**Azure app:** https://healthbridge-lab-app.azurewebsites.net

---

## Structuur van de demo (±30 min)

| Blok | Onderwerp | Tijd |
|------|-----------|------|
| 1 | Architectuur + threat model | 5 min |
| 2 | Live aanvallen op de app | 8 min |
| 3 | DevSecOps pipeline — bevindingen | 7 min |
| 4 | Azure cloud misconfiguraties | 5 min |
| 5 | Sentinel detectie + IR response | 5 min |

---

## Blok 1 — Architectuur + Threat Model (5 min)

**Wat tonen:** `docs/threat-model.md` + `infrastructure/bicep/`

**Kernpunten:**
- HealthBridge draait in Azure: App Service, Key Vault, Azure SQL, Storage, Sentinel
- VNet met 3 subnetten: Apps (publiek), Backend (intern), Management
- Intentionele misconfiguraties als aanvalsscenario:
  - `main.bicep:71` → Managed Identity krijgt **Contributor** op resource group (T1078.004)
  - `storage.bicep:63` → Key Vault geeft `get + list` op **alle** secrets (T1552.005)
- STRIDE-analyse toont de volledige attack path PHANTOM-MED

---

## Blok 2 — Live aanvallen (8 min)

**Open:** https://healthbridge-lab-app.azurewebsites.net

### 2a — Normale login
- Username: `admin` / Password: `admin123`
- Systeem werkt normaal

### 2b — SQL Injection: login bypass (OWASP A03, CWE-89)
- Logout → terug naar loginpagina
- **Username:** `' OR '1'='1' --`
- **Password:** `iets`
- → Ingelogd zonder geldig wachtwoord

**Uitleg (SQL-query):**
```sql
-- Wat de code genereert (app.py:69):
SELECT * FROM users WHERE username = '' OR '1'='1' --' AND password = 'iets'
-- '1'='1' is altijd True → altijd ingelogd
```

### 2c — SQL Injection: data dump (OWASP A03)
- Zoekpagina → zoek op: `' OR '1'='1`
- → **Alle patiëntrecords verschijnen**

### 2d — UNION SELECT: gebruikerstabel leaken
- Zoek: `' UNION SELECT username,password,3,4,5 FROM users--`
- → Gebruikersnamen + wachtwoorden in plaintext

### 2e — Error disclosure (OWASP A05, CWE-209)
- Zoek: `' INVALIDE`
- → Foutmelding lekt interne SQL-structuur

---

## Blok 3 — DevSecOps pipeline (7 min)

**Wat tonen:** `.github/workflows/security-pipeline.yml` + GitHub Actions tab

De pipeline draait automatisch bij elke push en blokkeert deployment als een scan faalt.

### Job 1 — Gitleaks (secrets scanning)
**Bevinding:** hardcoded `app.secret_key = 'healthbridge2024'` in `app/app.py:16`  
**Impact:** sessie-tokens kunnen worden geforgeerd (OWASP A02)  
**CWE:** CWE-798 — Use of Hard-coded Credentials

### Job 2 — Semgrep (SAST)
**Bevindingen:**
- `app.py:69` → SQL injection in login (CWE-89, OWASP A03)
- `app.py:106` → SQL injection in zoekopdracht (CWE-89)
- `app.py:16` → hardcoded secret (CWE-798)

**Laat zien:** Semgrep output in pipeline-log — exacte regel + uitleg

### Job 3 — Trivy (container scan / SCA)
**Bevindingen:** CVEs in Python-dependencies (`requirements.txt`)  
Trivy geeft CVSS-score, CVE-nummer en beschrijving per kwetsbaarheid

### Job 4 — OWASP ZAP (DAST)
**Wat het doet:** ZAP start de Flask-app lokaal en voert actieve aanvalsscan uit  
**Bevinding:** SQL injection gedetecteerd op `/login` en `/search`  
**Output:** HTML-rapport als pipeline-artifact downloadbaar

### Security gate
- Als **één** scan faalt → volledige pipeline stopt → deployment naar Azure geblokkeerd
- Dit is de DevSecOps-filosofie: kwetsbare code kan nooit in productie

---

## Blok 4 — Azure cloud misconfiguraties (5 min)

**Wat tonen:** PowerShell + Azure Portal

### Key Vault secret leak (T1552.005)
```powershell
az keyvault secret show --vault-name healthbridge-lab-kv --name sql-connection-string --query value -o tsv
```
**Output:** `Server=tcp:healthbridge-lab-sql...;Password=HealthBridge@Lab2024!;`

**Uitleg:** De Managed Identity van de app heeft `get + list` op alle secrets.  
In het aanvalsscenario steelt een aanvaller het Managed Identity token via het interne token-endpoint en roept daarmee Key Vault aan — zonder wachtwoord.

### Over-privileged RBAC (T1078.004)
```powershell
az role assignment list --assignee 4465f31a-031b-4ab8-b415-ca750d6b54e3 --query "[].{rol:roleDefinitionName, scope:scope}" -o table
```
**Toont:** Managed Identity heeft `Contributor` op de volledige resource group  
**Risico:** aanvaller kan nieuwe resources aanmaken, bestaande verwijderen, backdoor installeren

---

## Blok 5 — Sentinel detectie + IR (5 min)

**Wat tonen:** `blue-team/sentinel/kql-rules/` + `blue-team/incident-response/`

### KQL-regel 09 — SQL injection detectie
Open `09_sql_injection_attempt.kql`:
- Detecteert SQL-patronen (`OR 1=1`, `UNION SELECT`, `--`) in AppServiceHTTPLogs
- Triggert alert bij ≥3 pogingen in 5 minuten

### IR Playbook
- `ir-playbook.md`: NIST SP 800-61r2 — 6 fasen doorlopen
- `containment.ps1`: 5 geautomatiseerde stappen (sessies intrekken, NSG blokkeren, Logic App stoppen)

**Kernboodschap:** Van Sentinel-alert tot containment < 1 uur.

---

## Vragen die de lector waarschijnlijk stelt

| Vraag | Antwoord |
|-------|----------|
| Waarom is SQL injection nog steeds een probleem in 2026? | OWASP Top 10 A03 staat al decennialang op #3. String concatenation i.p.v. parameters is een klassieke developer-fout. |
| Wat had Semgrep in een echte pipeline voorkomen? | Het zou de code al geblokkeerd hebben vóór deployment — shift-left security. |
| Wat is het verschil tussen SAST en DAST? | SAST analyseert de broncode statisch (Semgrep). DAST valt de draaiende app actief aan (ZAP). Beide nodig: SAST mist runtime-context, DAST mist broncode-inzicht. |
| Waarom heeft de Managed Identity Contributor? | Intentionele misconfiguratie voor het lab — in productie zou dit Reader of een custom rol zijn. Dit is T1078.004 als aanvalspad. |
| Hoe werkt Key Vault met Managed Identity? | De app vraagt intern een token aan via het IDENTITY_ENDPOINT. Azure geeft een JWT terug zonder wachtwoord. Dat token gebruikt de app om Key Vault te bellen. |
| Wat is de remediatie voor SQL injection? | Geparametriseerde queries: `cursor.execute("SELECT * FROM users WHERE username=?", (username,))` |
