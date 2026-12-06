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
| Session hijacking via XSS cookie-diefstal | Flask `/login` (reflected XSS) + cookie zonder HttpOnly | **KRITIEK** | HttpOnly/Secure/SameSite cookies, CSP, output-escaping |
| Session forgery via hardcoded secret | Flask session (`secret_key`) | **HOOG** | Sterke, roterende secret_key uit Key Vault |
| Managed Identity token diefstal | IDENTITY_ENDPOINT | **HOOG** | Conditional Access, token binding |

**OWASP:** A02 (Cryptographic Failures), A05 (Security Misconfiguration), A07 (Auth Failures)  
**MITRE:** T1539 (Steal Web Session Cookie), T1550.004 (Web Session Cookie), T1078.004 (Cloud Accounts), T1557 (AiTM)

---

### 2. Tampering (gegevensmanipulatie)

| Aanval | Component | Risico | Maatregel |
|--------|-----------|--------|-----------|
| Stored XSS payload-injectie (persistente scripts) | `/notes`, `/announcement` | **HOOG** | Output-escaping (geen `\| safe`), CSP |
| Command injection: willekeurige commando's op de server | `/diagnostics` (`host`) | **KRITIEK** | Geen shell-aanroep; `subprocess` met argumentlijst + allowlist |
| Bicep misconfiguratie exploitatie | Azure RBAC | **HOOG** | Least privilege, PIM |

**OWASP:** A03 (Injection)  
**MITRE:** T1190 (Exploit Public-Facing App), T1059 (Command & Scripting Interpreter)

---

### 3. Repudiation (ontkenning)

| Risico | Component | Maatregel |
|--------|-----------|-----------|
| Geen audit trail voor uitgevoerde commando's/invoer | `/diagnostics`, SQLite (lokaal) | Input- en command-logging, Sentinel |
| Geen login-logging | Flask `/login` | App Insights integratie |

---

### 4. Information Disclosure (informatielek)

| Aanval | Component | Risico | Maatregel |
|--------|-----------|--------|-----------|
| Command injection dumpt users-tabel (RCE) | `/diagnostics` | **KRITIEK** | Geen shell; argumentlijst + allowlist |
| Zwakke, ongezouten MD5-hashes offline te kraken | `users`-tabel | **HOOG** | bcrypt/Argon2 met salt |
| Session-cookie leesbaar via JavaScript | cookie zonder HttpOnly | **HOOG** | `SESSION_COOKIE_HTTPONLY=True` + CSP |
| SQL-wachtwoord in Key Vault plaintext | Key Vault | **HOOG** | Secret rotatie, least privilege |
| Hardcoded session secret in broncode | `app.py` | **HOOG** | Secrets manager, Gitleaks gate |

**OWASP:** A02, A03, A05  
**CWE:** CWE-78 (OS Command Injection), CWE-79 (XSS), CWE-916 (Weak Password Hash), CWE-1004 (Cookie zonder HttpOnly), CWE-798 (Hardcoded Credentials)

---

### 5. Denial of Service

| Risico | Component | Maatregel |
|--------|-----------|-----------|
| Resource-uitputting via command injection | `/diagnostics` (RCE) | Geen shell-aanroep, process-limits |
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
   └─ Reflected XSS op de loginpagina (T1189/T1190)
      └─ Session-cookie van inloggend slachtoffer exfiltreren (T1539)
         └─ Sessieovername zonder wachtwoord (T1550.004)

2. Uitvoering & credential access (app-laag)
   └─ Command injection op /diagnostics -> RCE (T1059)
      └─ Dump users-tabel: username + MD5-hash (T1555)
         └─ Offline kraken van ongezouten MD5-hashes (T1110.002)

3. Cloud pivot
   └─ Managed Identity token via IDENTITY_ENDPOINT (T1552.005)
      └─ Key Vault: sql-connection-string ophalen

4. Lateral movement & privilege escalation
   └─ SQL Server connectie met gestolen credentials (T1021)
      └─ Contributor-rol misbruiken op resource group (T1078.004)
         └─ Nieuwe backdoor-identity aanmaken
```

---

## Risicorangschikking (CVSS)

| Bevinding | CVSS Score | Prioriteit |
|-----------|------------|------------|
| Command injection / RCE (`/diagnostics`) | 9.8 (Kritiek) | P1 |
| Managed Identity over-privileged | 9.1 (Kritiek) | P1 |
| XSS → session hijacking (reflected + stored, cookie zonder HttpOnly) | 8.8 (Hoog) | P1 |
| Hardcoded session secret (session forgery) | 7.5 (Hoog) | P2 |
| Zwakke wachtwoord-hashing (ongezouten MD5) | 7.5 (Hoog) | P2 |
| Key Vault brede toegang | 7.2 (Hoog) | P2 |

---

## Remediatie

| Bevinding | Fix |
|-----------|-----|
| Command injection | Geen shell: `subprocess.run(["getent","hosts",host])` (argumentlijst) + input-allowlist |
| XSS (reflected + stored) | Output-escaping — verwijder `\| safe`, laat Jinja-autoescaping aan; `Content-Security-Policy`-header |
| Cookie leesbaar via JS | `SESSION_COOKIE_HTTPONLY=True` + `SECURE=True` + `SAMESITE='Lax'` |
| Hardcoded secret | `app.secret_key = os.environ.get('FLASK_SECRET_KEY')` + secret in Key Vault |
| Zwakke wachtwoord-hashing | bcrypt/Argon2 met per-gebruiker salt i.p.v. ongezouten MD5 |
| Over-privileged identity | RBAC: Reader-rol i.p.v. Contributor |
| Key Vault brede toegang | Secret-specifieke policy per applicatie |
