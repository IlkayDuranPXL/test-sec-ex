# Remediatierapport — HealthBridge Kwetsbaarheden
**Team:** Burak, Ilkay, Ferre  
**Datum:** december 2026  
**Referentie:** Pipeline-bevindingen + OWASP Top 10 2021

---

## Overzicht bevindingen

| ID | Scanner | Bestand | Lijn | Kwetsbaarheid | CVSS | Status |
|----|---------|---------|------|---------------|------|--------|
| F-01 | Semgrep + ZAP | `app/app.py` | 69 | SQL Injection — login | 9.8 | Open |
| F-02 | Semgrep + ZAP | `app/app.py` | 106 | SQL Injection — zoekfunctie | 9.8 | Open |
| F-03 | Semgrep + Gitleaks | `app/app.py` | 16 | Hardcoded Flask secret_key | 8.1 | Open |
| F-04 | Checkov | `infrastructure/bicep/` | — | Key Vault soft delete uitgeschakeld | 6.5 | Open |
| F-05 | Checkov | `infrastructure/bicep/` | — | App Service zonder HTTPS-only | 7.5 | Open |
| F-06 | Manueel | `infrastructure/bicep/main.bicep` | 71 | Managed Identity Contributor-rol op RG | 8.8 | Open |

---

## F-01 / F-02 — SQL Injection (CWE-89, OWASP A03)

### Kwetsbare code
```python
# app.py:69 — login
query = f"SELECT * FROM users WHERE username = '{username}' AND password = '{password}'"
cursor.execute(query)

# app.py:106 — zoekfunctie
query = f"SELECT * FROM patients WHERE name LIKE '%{search}%'"
cursor.execute(query)
```

### Aanval
```
username: ' OR '1'='1' --
→ SELECT * FROM users WHERE username = '' OR '1'='1' --' AND password = '...'
→ Altijd True → authenticatie volledig omzeild
```

### Geremiatieerde code
```python
# login — geparametriseerde query
cursor.execute(
    "SELECT * FROM users WHERE username = ? AND password = ?",
    (username, password)
)

# zoekfunctie — geparametriseerde query
cursor.execute(
    "SELECT * FROM patients WHERE name LIKE ?",
    (f"%{search}%",)
)
```

### Verificatie
Na de fix:
- Semgrep vindt geen `sql-injection-fstring` meer → job groen
- ZAP vindt geen SQL injection meer → job groen
- Security gate: deployment toegestaan

---

## F-03 — Hardcoded Flask secret_key (CWE-798, OWASP A02)

### Kwetsbare code
```python
# app.py:16
app.secret_key = 'healthbridge2024'
```

### Aanval — Flask Session Forgery
```bash
# Stap 1: log in als normale gebruiker → kopieer sessiecookie uit browser
# Stap 2: decodeer de sessie
pip install flask-unsign
flask-unsign --decode --cookie '<jouw_cookie>'
# Output: {"user": "dr.peeters", "_fresh": true}

# Stap 3: forge een admin-sessie met het gestolen secret
flask-unsign --sign --secret 'healthbridge2024' --cookie '{"user": "admin", "_fresh": true}'
# Output: eyJfdXNlciI6ICJhZG1pbiJ9...

# Stap 4: plak de geforgede cookie in de browser (DevTools → Application → Cookies)
# Resultaat: je bent nu ingelogd als admin zonder wachtwoord
```

### Geremiatieerde code
```python
import os
app.secret_key = os.environ.get('FLASK_SECRET_KEY')
if not app.secret_key:
    raise RuntimeError("FLASK_SECRET_KEY niet ingesteld — start de app niet zonder secret")
```

Sla de waarde op in Azure Key Vault en inject via App Service environment variables.

### Verificatie
Na de fix:
- Gitleaks vindt geen hardcoded secret meer → job groen
- Semgrep vindt geen `hardcoded-flask-secret` meer → job groen
- Session forgery is niet meer mogelijk (secret is onbekend voor aanvaller)

---

## F-04 — Key Vault soft delete (Checkov CKV_AZURE_131)

### Probleem
Key Vault heeft `enableSoftDelete: false` → als een aanvaller secrets verwijdert, zijn ze permanent weg en niet herstelbaar.

### Fix in Bicep
```bicep
resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  properties: {
    enableSoftDelete: true          // herstelperiode van 90 dagen
    enablePurgeProtection: true     // voorkomt definitief verwijderen
    softDeleteRetentionInDays: 90
  }
}
```

---

## F-05 — App Service zonder HTTPS-only (Checkov CKV_AZURE_189)

### Probleem
App Service staat HTTP toe → credentials kunnen in plaintext worden onderschept.

### Fix in Bicep
```bicep
resource webApp 'Microsoft.Web/sites@2023-01-01' = {
  properties: {
    httpsOnly: true
  }
}
```

---

## F-06 — Managed Identity Contributor-rol (manueel, T1078.004)

### Probleem
```
Rol: Contributor
Scope: /subscriptions/.../resourcegroups/healthbridge-lab-rg
```
Een aanvaller met het Managed Identity token kan nieuwe resources aanmaken, bestaande verwijderen, en backdoors installeren.

### Fix
```bicep
// In plaats van Contributor (volledig beheer):
var roleDefinitionId = 'b24988ac-6180-42a0-ab88-20f7382dd24c' // Contributor

// Gebruik een custom rol of minimale built-in rol:
var roleDefinitionId = 'acdd72a7-3385-48ef-bd42-f606fba81ae7' // Reader
// + specifieke data-rollen per resource waar nodig:
// - Key Vault Secrets User (voor secrets lezen)
// - Storage Blob Data Reader (voor blob-toegang)
// - AcrPull (voor container registry — al correct)
```

---

## Impact van remediatie op de pipeline

| Voor fix | Na fix |
|----------|--------|
| Gitleaks: FAIL | Gitleaks: PASS |
| Semgrep: FAIL (2 findings) | Semgrep: PASS |
| Trivy: PASS | Trivy: PASS |
| ZAP: FAIL (SQL injection) | ZAP: PASS |
| Checkov: FAIL | Checkov: PASS |
| **Security gate: GEBLOKKEERD** | **Security gate: DEPLOYMENT TOEGESTAAN** |

Dit is de DevSecOps-filosofie in de praktijk: de pipeline detecteert kwetsbaarheden automatisch en blokkeert deployment totdat de code veilig is.
