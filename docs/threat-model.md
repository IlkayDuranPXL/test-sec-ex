# Threat Model — HealthBridge Lab
**Methode:** STRIDE  
**Scope:** HealthBridge webapplicatie + Azure-infrastructuur  
**Datum:** 2026-12-05

---

## Architectuuroverzicht

```
[Browser] ──HTTPS──► [App Service: Flask app]
                            │
                    [Managed Identity]
                       │         │
              [Key Vault]    [Azure SQL]
                            │
                     [Storage Account]
                            │
                    [Sentinel / LAWS]
```

---

## STRIDE-analyse

### 1. Spoofing (identiteitsvervalsing)

| Aanval | Component | Risico | Maatregel |
|--------|-----------|--------|-----------|
| SQL injection login bypass | Flask `/login` | **KRITIEK** | Geparametriseerde queries, MFA |
| Session hijacking via zwakke secret | Flask session | **HOOG** | Sterke, roterende secret_key |
| Managed Identity token diefstal | IDENTITY_ENDPOINT | **HOOG** | Conditional Access, token binding |

**OWASP:** A02 (Cryptographic Failures), A07 (Auth Failures)  
**MITRE:** T1078.004 (Cloud Accounts), T1557 (AiTM)

---

### 2. Tampering (gegevensmanipulatie)

| Aanval | Component | Risico | Maatregel |
|--------|-----------|--------|-----------|
| SQL injection data-aanpassing | `/search` endpoint | **KRITIEK** | Input validatie, WAF |
| Bicep misconfiguratie exploitatie | Azure RBAC | **HOOG** | Least privilege, PIM |

**OWASP:** A03 (Injection)  
**MITRE:** T1190 (Exploit Public-Facing App)

---

### 3. Repudiation (ontkenning)

| Risico | Component | Maatregel |
|--------|-----------|-----------|
| Geen audit trail voor SQL queries | SQLite (lokaal) | Query logging, Sentinel |
| Geen login-logging | Flask `/login` | App Insights integratie |

---

### 4. Information Disclosure (informatielek)

| Aanval | Component | Risico | Maatregel |
|--------|-----------|--------|-----------|
| SQL UNION dump van users-tabel | `/search` | **KRITIEK** | Parameterized queries |
| Stack trace in foutmelding | Flask debug | **HOOG** | `DEBUG=False` in productie |
| SQL-wachtwoord in Key Vault plaintext | Key Vault | **HOOG** | Secret rotatie, least privilege |
| Hardcoded session secret in broncode | `app.py` | **HOOG** | Secrets manager, Gitleaks gate |

**OWASP:** A02, A03, A05  
**CWE:** CWE-89 (SQL Injection), CWE-798 (Hardcoded Credentials), CWE-209 (Error Info Exposure)

---

### 5. Denial of Service

| Risico | Component | Maatregel |
|--------|-----------|-----------|
| Zware SQL-queries via injectie | Azure SQL | Query timeout, rate limiting |
| App Service overbelasting | B1-tier (1 core) | Auto-scaling, WAF rate limit |

---

### 6. Elevation of Privilege (rechtenverhoging)

| Aanval | Component | Risico | Maatregel |
|--------|-----------|--------|-----------|
| Managed Identity heeft Contributor op RG | Azure RBAC | **KRITIEK** | Least privilege RBAC |
| Key Vault geeft `get+list` op alle secrets | Key Vault | **HOOG** | Secret-specifieke policies |
| PIM niet afgedwongen voor admin-rollen | Entra ID | **HOOG** | PIM activeren |

**MITRE:** T1548.005 (PIM Abuse), T1552.005 (Cloud Credentials), T1078.004

---

## Attack Path — PHANTOM-MED

```
1. Initiële toegang
   └─ SQL injection login bypass (T1190)
      └─ UNION SELECT dump: users + wachtwoorden (T1555)

2. Cloud pivot
   └─ Managed Identity token via IDENTITY_ENDPOINT (T1552.005)
      └─ Key Vault: sql-connection-string ophalen

3. Lateral movement
   └─ SQL Server connectie met gestolen credentials (T1021)
      └─ Volledige database dump: patiëntgegevens (T1537)

4. Privilege escalation
   └─ Contributor-rol misbruiken op resource group (T1078.004)
      └─ Nieuwe backdoor-identity aanmaken
```

---

## Risicorangschikking (CVSS)

| Bevinding | CVSS Score | Prioriteit |
|-----------|------------|------------|
| SQL Injection (login + search) | 9.8 (Kritiek) | P1 |
| Managed Identity over-privileged | 9.1 (Kritiek) | P1 |
| Hardcoded session secret | 7.5 (Hoog) | P2 |
| Key Vault brede toegang | 7.2 (Hoog) | P2 |
| Error disclosure | 5.3 (Gemiddeld) | P3 |

---

## Remediatie

| Bevinding | Fix |
|-----------|-----|
| SQL Injection | Geparametriseerde queries: `cursor.execute("SELECT * FROM users WHERE username=?", (username,))` |
| Hardcoded secret | `app.secret_key = os.environ.get('FLASK_SECRET_KEY')` + secret in Key Vault |
| Over-privileged identity | RBAC: Reader-rol i.p.v. Contributor |
| Key Vault brede toegang | Secret-specifieke policy per applicatie |
| Error disclosure | `app.config['PROPAGATE_EXCEPTIONS'] = False` in productie |
