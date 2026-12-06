# HealthBridge Security Assessment
**Vak:** Security Expert — 3e Bachelor Systeem- & Netwerkbeheer, PXL Hogeschool  
**Team:** Burak, Ilkay, Ferre  
**Live app:** https://healthbridge-lab-app.azurewebsites.net

---

## Scenario

HealthBridge NV is een fictief Belgisch zorgbedrijf met een online patiëntenportaal dat volledig in Microsoft Azure draait. Het project demonstreert een volledig security-assessment: van kwetsbare applicatie en cloud-misconfiguraties tot DevSecOps-pipeline, Sentinel-detectie en incident response.

**Aanvalsscenario (PHANTOM-MED):** SQL injection op de webapplicatie → credential diefstal → pivot naar Azure cloud via over-privileged Managed Identity → Key Vault secret leak.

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
│   ├── scripts/                     # Aanvalsscripts (lab-gebruik)
│   └── configs/                     # Evilginx2, GoPhish configuraties
├── blue-team/
│   ├── sentinel/
│   │   └── kql-rules/               # 9 KQL-detectieregels (MITRE ATT&CK gemapt)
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
- **Semgrep** — SAST: SQL injection en credentials in broncode (CWE-89)
- **Trivy** — CVEs in Docker image en Python-dependencies
- **OWASP ZAP** — DAST: dynamische aanvalsscan op de draaiende app

Pipeline blokkeert deployment automatisch bij elke HIGH/CRITICAL bevinding.

### Kwetsbare Flask-app (OWASP Top 10)
| Kwetsbaarheid | Locatie | CWE |
|---------------|---------|-----|
| SQL Injection (login bypass) | `app.py:69` | CWE-89 |
| SQL Injection (data dump) | `app.py:106` | CWE-89 |
| Hardcoded session secret | `app.py:16` | CWE-798 |
| Error disclosure | `app.py:110` | CWE-209 |

### Azure Misconfiguraties (intentioneel)
| Misconfiguratie | Resource | MITRE |
|-----------------|----------|-------|
| Managed Identity heeft Contributor op RG | `main.bicep:71` | T1078.004 |
| Key Vault geeft `get+list` op alle secrets | `storage.bicep:63` | T1552.005 |

### Microsoft Sentinel (9 KQL-regels)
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
| 09 | SQL injection poging | T1190 |

---

## Lokaal draaien

```bash
cd app
docker compose up -d
# App beschikbaar op http://localhost:8080
```

**Testgebruikers:**
- `admin` / `admin123`
- `dr.peeters` / `Peeters!456`

**SQL injection demo:**
- Login bypass: username `' OR '1'='1' --`
- Data dump: zoek op `' OR '1'='1`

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

- **MITRE ATT&CK** — 9 technieken gemapt over de volledige kill chain
- **OWASP Top 10** — A02, A03, A05 geïmplementeerd en gedetecteerd
- **NIST SP 800-61r2** — Incident Response framework (6 fasen)
- **STRIDE** — Threat modeling van de volledige architectuur
- **CIS Benchmarks** — Azure-hardening als referentie voor remediatie
- **ISO/IEC 27001:2022** — Annex A-controls gekoppeld aan elke maatregel

---

## Documentatie

- [**Eindrapport**](docs/rapport/eindrapport.md) — hoofddocument (±10 pagina's, voor indiening)
- [Schema's](docs/schemas/README.md) — infrastructuur, architectuur, pipeline, attack path, SOC-flow
- [CTI-rapport](docs/cti-report.md) — dreigingsactor ALPHV/BlackCat + TTP-mapping
- [Threat model](docs/threat-model.md) — STRIDE-analyse + CVSS
- [Remediatierapport](docs/remediatie-rapport.md) — bevindingen + fixes + pipeline-impact
- [ISO 27001-mapping](docs/iso27001-mapping.md) — Annex A-controls per maatregel
- [Demo-gids](docs/demo-guide.md) — presentatie stap voor stap
- [Opname-draaiboek](docs/opname-draaiboek.md) — shot-per-shot script voor de demo-video
- [AI-log](docs/ai-log.md) — AI-gebruik gedocumenteerd
- [Reflectie](docs/reflectie.md) — technische keuzes + leerpunten
- [IR Playbook](blue-team/incident-response/ir-playbook.md) — NIST incident response
