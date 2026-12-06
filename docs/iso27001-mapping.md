# ISO/IEC 27001:2022 — Control-mapping HealthBridge

**Team:** Burak, Ilkay, Ferre
**Vak:** Security Expert — 3e Bachelor SNB, PXL Hogeschool
**Standaard:** ISO/IEC 27001:2022 — Annex A (93 controls, 4 thema's)

Dit document koppelt de maatregelen uit het HealthBridge-project aan de relevante Annex A-controls van ISO/IEC 27001:2022. Het toont hoe onze technische oplossing aansluit bij een erkende internationale beheerstandaard, naast de operationele frameworks MITRE ATT&CK en NIST SP 800-61r2.

> **Context:** ISO 27001 beschrijft *wat* beheerst moet worden (een Information Security Management System), MITRE ATT&CK beschrijft *hoe aanvallers werken*, en NIST SP 800-61r2 beschrijft *hoe je op incidenten reageert*. Samen dekken ze governance, dreiging en respons.

---

## 1. Mapping per Annex A-thema

### A.5 — Organisatorische controls

| Control | Titel | Toepassing in HealthBridge | Artefact |
|---------|-------|----------------------------|----------|
| A.5.7 | Threat intelligence | CTI-rapport koppelt het scenario aan ALPHV/BlackCat (CISA AA24-060A, MITRE G1006) | `docs/cti-report.md` |
| A.5.23 | Informatiebeveiliging bij cloud­diensten | Azure-hardening: netwerksegmentatie, private endpoint, Key Vault | `infrastructure/bicep/` |
| A.5.24 | Planning en voorbereiding incident response | NIST SP 800-61r2 playbook (6 fasen) | `blue-team/incident-response/ir-playbook.md` |
| A.5.25 | Beoordeling en beslissing over security events | Sentinel-alerts → triage → beslissing | `blue-team/sentinel/` |
| A.5.26 | Reactie op informatiebeveiligingsincidenten | Geautomatiseerde containment-stappen | `containment.ps1` |
| A.5.30 | ICT-gereedheid voor bedrijfscontinuïteit | Recovery-checklist + Key Vault soft delete/purge protection | `recovery-checklist.md` |

### A.6 — Mensgerichte controls

| Control | Titel | Toepassing | Artefact |
|---------|-------|------------|----------|
| A.6.3 | Bewustwording en training | Phishing-scenario (Evilginx2/GoPhish) toont het belang van gebruikersbewustzijn | `red-team/configs/` |

### A.8 — Technologische controls

| Control | Titel | Toepassing in HealthBridge | Artefact |
|---------|-------|----------------------------|----------|
| A.8.2 | Toegangsrechten met verhoogde privileges | **Bevinding F-06**: Managed Identity had Contributor → fix naar least privilege | `main.bicep:71`, `remediatie-rapport.md` |
| A.8.3 | Beperking van toegang tot informatie | Key Vault access policy beperken tot benodigde secrets (F-04) | `modules/storage.bicep` |
| A.8.5 | Veilige authenticatie | SQL injection login bypass (F-01) + aanbeveling MFA | `app.py:69` |
| A.8.8 | Beheer van technische kwetsbaarheden | DevSecOps-pipeline: Semgrep, Trivy, Gitleaks, ZAP, Checkov | `.github/workflows/security-pipeline.yml` |
| A.8.9 | Configuratiebeheer | Infrastructure-as-Code (Bicep) + Checkov IaC-scan | `infrastructure/bicep/` |
| A.8.12 | Preventie van datalekken | Sentinel-detectie exfiltratie (KQL 07/08) | `blue-team/sentinel/kql-rules/` |
| A.8.15 | Logging | Log Analytics Workspace verzamelt app-, SQL- en Key Vault-logs | `modules/sentinel.bicep` |
| A.8.16 | Monitoringactiviteiten | 9 Sentinel KQL-detectieregels over de volledige kill chain | `blue-team/sentinel/kql-rules/` |
| A.8.24 | Gebruik van cryptografie | **Bevinding F-03**: hardcoded Flask secret → fix naar Key Vault + env var | `app.py:16` |
| A.8.25 | Veilige ontwikkelingslevenscyclus | Shift-left security in de CI/CD-pipeline | `.github/workflows/` |
| A.8.28 | Veilig programmeren | **Bevinding F-01/F-02**: SQL injection → geparametriseerde queries | `remediatie-rapport.md` |

---

## 2. Koppeling bevinding → ISO-control → fix

| Bevinding | CVSS | ISO 27001-control | Remediatie |
|-----------|------|-------------------|------------|
| F-01/02 SQL Injection | 9.8 | A.8.28 Veilig programmeren | Geparametriseerde queries |
| F-03 Hardcoded secret | 8.1 | A.8.24 Cryptografie | Secret naar Key Vault |
| F-04 Key Vault soft delete | 6.5 | A.8.3 Toegangsbeperking | `enableSoftDelete` + purge protection |
| F-05 Geen HTTPS-only | 7.5 | A.8.24 Cryptografie | `httpsOnly: true` |
| F-06 Over-privileged identity | 8.8 | A.8.2 Verhoogde privileges | Least privilege RBAC |

---

## 3. Verband met de andere frameworks

```mermaid
flowchart LR
    ISO["ISO 27001:2022<br/>governance / ISMS<br/>WAT beheersen"]
    ATK["MITRE ATT&CK<br/>HOE aanvallers werken"]
    NIST["NIST SP 800-61r2<br/>HOE reageren op incident"]

    ISO -->|A.5.7 threat intelligence| ATK
    ISO -->|A.5.24 incident response planning| NIST
    ATK -->|TTP's detecteren| NIST
```

- **ISO A.5.7** (threat intelligence) → operationeel ingevuld met **MITRE ATT&CK** TTP-mapping.
- **ISO A.5.24–A.5.26** (incident response) → operationeel ingevuld met het **NIST**-playbook.
- **ISO A.8.8 / A.8.25** (kwetsbaarheidsbeheer / secure SDLC) → operationeel ingevuld met de **DevSecOps-pipeline**.

Zo is ISO 27001 niet alleen een papieren norm, maar is elke control gekoppeld aan een concreet, reproduceerbaar artefact in deze repository.

---

## 4. Bronnen

- ISO/IEC 27001:2022 — *Information security management systems — Requirements*, Annex A
- ISO/IEC 27002:2022 — *Information security controls* (implementatierichtlijn)
- Zie ook: `docs/cti-report.md`, `docs/threat-model.md`, `docs/remediatie-rapport.md`
