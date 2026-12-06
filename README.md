# HealthBridge Security Assessment
**Vak:** Security Expert — 3e Bachelor Systeem- & Netwerkbeheer, PXL Hogeschool  
**Team:** Burak, Ilkay, Ferre  
**Live app:** https://healthbridge-lab-app.azurewebsites.net

---

## Scenario

HealthBridge NV is een fictief Belgisch zorgbedrijf met een online patiëntenportaal dat volledig in Microsoft Azure draait. Het project demonstreert een volledig security-assessment: van kwetsbare applicatie en cloud-misconfiguraties tot DevSecOps-pipeline, Sentinel-detectie en incident response.

**Aanvalsscenario (PHANTOM-MED):** een aanvaller onderschept een **session token** van een inloggende zorgverlener via **cross-site scripting** (applicatie-laag MitM) → neemt de sessie over zonder wachtwoord → misbruikt een **command injection** in het portaal (RCE) → leest de broncode uit en vindt het **hardcoded session-secret** → forged daarmee een **admin-sessie** en neemt het account volledig over, zonder ooit een wachtwoord. De zwakke **ongezouten MD5**-wachtwoordopslag en de cloud-pivot (over-privileged Managed Identity → Key Vault) blijven als risico's gedocumenteerd in het [CTI-rapport](docs/cti-report.md). Dezelfde TTP (diefstal van sessiecookies, MITRE **T1539**) verbindt de app-laag met het cloud-AiTM-phishingscenario.

---

## Projectstructuur

```
├── .github/
│   └── workflows/
│       └── security-pipeline.yml   # CI/CD: Gitleaks + Semgrep + Trivy + OWASP ZAP
├── app/                             # Kwetsbare Flask-webapplicatie
│   ├── app.py                       # OWASP A02, A03, A05 intentioneel ingebouwd
│   ├── Dockerfile
│   ├── requirements.txt
│   └── templates/
├── infrastructure/
│   └── bicep/                       # Azure IaC: App Service, SQL, Key Vault, Sentinel
│       ├── main.bicep
│       └── modules/
├── red-team/
│   ├── tools/                       # App-laag offensive tooling (XSS-capture, session forgery)
│   └── scanning/                    # DAST-runbook (OWASP ZAP)
├── blue-team/
│   ├── sentinel/
│   │   └── kql-rules/               # 10 KQL-detectieregels (MITRE ATT&CK gemapt)
│   └── incident-response/           # NIST IR playbook + geautomatiseerde containment
└── docs/
    ├── ai-log.md                    # AI-gebruik per interactie
    ├── threat-model.md              # STRIDE-analyse + CVSS-scores
    ├── demo-guide.md                # Stap-voor-stap presentatiegids
    └── reflectie.md                 # Technische keuzes + leerpunten
```

---

## Kerncomponenten

### DevSecOps Security Pipeline
GitHub Actions workflow met 4 security scanners:
- **Gitleaks** — detecteert hardcoded secrets (OWASP A02, CWE-798)
- **Semgrep** — SAST: command injection, `| safe`-XSS en hardcoded secrets in broncode (CWE-78/79/798)
- **Trivy** — CVEs in Docker image en Python-dependencies
- **OWASP ZAP** — DAST: dynamische aanvalsscan op de draaiende app (vindt de reflected XSS)

Pipeline blokkeert deployment automatisch bij elke HIGH/CRITICAL bevinding.

### Kwetsbare Flask-app (OWASP Top 10)
| Kwetsbaarheid | Locatie | OWASP / CWE |
|---------------|---------|-------------|
| Reflected XSS (`msg` op loginpagina) | `app.py` `/login` + `login.html` | A03 / CWE-79 |
| Stored XSS (site-brede mededeling-banner) | `app.py` `/announcement` | A03 / CWE-79 |
| Stored XSS (teamberichten) | `app.py` `/notes` + `notes.html` | A03 / CWE-79 |
| Command injection / RCE (`host` op /diagnostics) | `app.py` `/diagnostics` | A03 / CWE-78 |
| Session-cookie zonder HttpOnly (leesbaar via JS) | `app.py` `SESSION_COOKIE_HTTPONLY=False` | A05 / CWE-1004 |
| Hardcoded session secret (`healthbridge2024`) | `app.py` `secret_key` | A02 / CWE-798 |
| Zwakke wachtwoord-hashing (ongezouten MD5) | `init_db.sql` | A02 / CWE-916 |

### Azure Misconfiguraties (intentioneel)
| Misconfiguratie | Resource | MITRE |
|-----------------|----------|-------|
| Managed Identity heeft Contributor op RG | `main.bicep:71` | T1078.004 |
| Key Vault geeft `get+list` op alle secrets | `storage.bicep:63` | T1552.005 |

### Microsoft Sentinel (10 KQL-regels)
| # | Detectie | MITRE |
|---|----------|-------|
| 01 | AiTM phishing sign-in | T1566.002 |
| 02 | Impossible travel | T1078 |
| 03 | Service principal enumeration | T1526 |
| 04 | Credential toegevoegd aan SP | T1098.001 |
| 05 | PIM privilege escalation | T1548.005 |
| 06 | Managed Identity IMDS-toegang | T1552.005 |
| 07 | Key Vault bulk secret access | T1530 |
| 08 | Logic App exfiltratie | T1537 |
| 09 | XSS / command injection poging (app-laag) | T1190 / T1059 |

---

## Lokaal draaien

```bash
cd app
docker compose up -d
# App beschikbaar op http://localhost:8080
```

**Testgebruikers** (wachtwoorden worden als ongezouten MD5 opgeslagen):
- `admin` / `admin123`
- `dr.peeters` / `Peeters!456`

**Aanvalsketen-demo (XSS → sessieovername → RCE → source disclosure → session forgery):**
```bash
cd red-team/tools
pip install -r requirements.txt

# 1. Session capture via reflected XSS op de loginpagina (wacht op een echte login)
python live_capture.py --url http://localhost:8080 --vector reflected

# 2. Command injection op /diagnostics (handmatig in de browser), bv. `&& cat app.py`
#    -> onthult het hardcoded secret 'healthbridge2024'

# 3. Finale: forge met dat secret een admin-sessie (zonder wachtwoord)
python session_demo.py --secret healthbridge2024 --user admin --url http://localhost:8080
```
Zie [`red-team/tools/MITM_DEMO.md`](red-team/tools/MITM_DEMO.md) voor de volledige uitleg.

---

## Azure deployment

```powershell
$env:SQL_ADMIN_PASSWORD = "HealthBridge@Lab2024!"
az deployment group create \
  --resource-group healthbridge-lab-rg \
  --template-file infrastructure/bicep/main.bicep \
  --parameters infrastructure/bicep/main.bicepparam
```

---

## Frameworks & standaarden

- **MITRE ATT&CK** — kill-chain-technieken gemapt (T1539, T1190, T1059, T1078, T1552.005, …)
- **OWASP Top 10** — A02, A03, A05 geïmplementeerd en gedetecteerd
- **NIST SP 800-61r2** — Incident Response framework (6 fasen)
- **STRIDE** — Threat modeling van de volledige architectuur
- **CIS Benchmarks** — Azure-hardening als referentie voor remediatie

---

## Documentatie

- [Demo-gids](docs/demo-guide.md) — presentatie stap voor stap
- [Threat model](docs/threat-model.md) — STRIDE-analyse + CVSS
- [AI-log](docs/ai-log.md) — AI-gebruik gedocumenteerd
- [Reflectie](docs/reflectie.md) — technische keuzes + leerpunten
- [IR Playbook](blue-team/incident-response/ir-playbook.md) — NIST incident response
