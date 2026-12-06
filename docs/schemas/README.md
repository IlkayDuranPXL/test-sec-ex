# Schema's — HealthBridge Security Assessment
**Team:** Burak, Ilkay, Ferre
**Vak:** Security Expert — 3e Bachelor SNB, PXL Hogeschool

Dit document bevat de infrastructuur-, architectuur-, pipeline-, aanvals- en detectieschema's van het project. Alle diagrammen zijn in [Mermaid](https://mermaid.js.org/) en renderen rechtstreeks in GitHub. Voor het eindrapport (PDF) kunnen ze als PNG geëxporteerd worden via <https://mermaid.live>.

---

## 1. Infrastructuurschema (Azure)

Fysieke/cloud-topologie: resource group, netwerksegmentatie (VNet + 3 subnets met NSG's), de Azure-resources en hun koppelingen.

```mermaid
flowchart TB
    Internet([Internet / Gebruiker])

    subgraph RG["Resource Group: healthbridge-lab-rg (West Europe)"]
        direction TB

        subgraph VNET["VNet 10.0.0.0/16"]
            direction TB
            subgraph SNAPPS["Subnet apps 10.0.1.0/24 — NSG: 443 inbound"]
                APP["App Service (B1)<br/>Flask patiëntenportaal<br/>System-assigned Managed Identity"]
            end
            subgraph SNBACK["Subnet backend 10.0.2.0/24 — NSG: privé"]
                SQL["Azure SQL Database<br/>patiëntgegevens"]
                PE["Private Endpoint"]
            end
            subgraph SNMGMT["Subnet management 10.0.3.0/24"]
                MGMT["Beheer / Kudu"]
            end
        end

        ACR["Azure Container Registry<br/>app image"]
        KV["Key Vault<br/>sql-connection-string"]
        ST["Storage Account<br/>blob + diagnostiek"]
        LAW["Log Analytics Workspace"]
        SENT["Microsoft Sentinel<br/>9 KQL-regels + workbook"]
    end

    Internet -->|HTTPS 443| APP
    APP -->|pull image| ACR
    APP -->|Managed Identity token| KV
    APP -->|Private Endpoint| PE --> SQL
    APP -->|blob| ST
    APP -.diagnostische logs.-> LAW
    SQL -.audit logs.-> LAW
    KV -.audit logs.-> LAW
    LAW --> SENT

    classDef vuln fill:#ffe0e0,stroke:#c0392b,stroke-width:2px;
    classDef soc fill:#e0f0ff,stroke:#2980b9,stroke-width:2px;
    class APP,KV vuln;
    class LAW,SENT soc;
```

> **Rood omrand** = component met een intentionele kwetsbaarheid/misconfiguratie (over-privileged Managed Identity, brede Key Vault-policy). **Blauw omrand** = SOC/detectielaag.

---

## 2. Architectuurschema (applicatie + datastromen)

Logische applicatie-architectuur: componenten, requests en waar de OWASP-kwetsbaarheden zitten.

```mermaid
flowchart LR
    U([Gebruiker<br/>browser])

    subgraph FLASK["Flask-applicatie (app/app.py)"]
        direction TB
        R1["/login<br/>A03 SQL injection — CWE-89"]
        R2["/search<br/>A03 SQL injection — CWE-89"]
        R3["Session<br/>A02 hardcoded secret — CWE-798"]
        R4["Error handler<br/>A05 stack trace — CWE-209"]
    end

    DB[(Database<br/>users + patients)]
    KV["Key Vault<br/>secrets"]
    MI["Managed Identity"]

    U -->|HTTPS| R1
    U -->|HTTPS| R2
    R1 --> R3
    R1 -->|f-string query| DB
    R2 -->|f-string query| DB
    R3 -.sessiecookie.-> U
    FLASK --> MI --> KV --> DB

    classDef vuln fill:#ffe0e0,stroke:#c0392b,stroke-width:2px;
    class R1,R2,R3,R4 vuln;
```

**Datastroom samengevat:** browser → HTTPS → Flask-route → (kwetsbare) SQL-query → database. De app haalt de DB-connectiestring op uit Key Vault via de Managed Identity — precies de keten die de aanvaller in het scenario misbruikt.

---

## 3. DevSecOps-pipeline (shift-left)

GitHub Actions workflow: 5 parallelle security-scanners + security gate die deployment blokkeert.

```mermaid
flowchart LR
    DEV([git push / PR]) --> CI{{"GitHub Actions"}}

    CI --> S1["Gitleaks<br/>secrets — A02"]
    CI --> S2["Semgrep<br/>SAST — A03"]
    CI --> S3["Trivy<br/>CVE's image + deps"]
    CI --> S4["OWASP ZAP<br/>DAST live app"]
    CI --> S5["Checkov<br/>IaC Bicep"]

    S1 --> GATE
    S2 --> GATE
    S3 --> GATE
    S4 --> GATE
    S5 --> GATE

    GATE{"Security Gate<br/>HIGH/CRITICAL?"}
    GATE -->|ja| BLOCK["Deployment GEBLOKKEERD"]
    GATE -->|nee| DEPLOY["Deployment TOEGESTAAN"]

    classDef fail fill:#ffe0e0,stroke:#c0392b,stroke-width:2px;
    classDef ok fill:#e0ffe0,stroke:#27ae60,stroke-width:2px;
    class BLOCK fail;
    class DEPLOY ok;
```

Dekt 4 van de 5 DevSecOps-lagen: **SAST** (Semgrep), **SCA** (Trivy), **Secrets** (Gitleaks), **DAST** (ZAP) + **IaC-scanning** (Checkov).

---

## 4. Aanvalspad — PHANTOM-MED (MITRE ATT&CK kill chain)

```mermaid
flowchart TB
    A1["1. Initiële toegang<br/>Evilginx2 phishing<br/>T1566.002"]
    A2["2. Credential diefstal<br/>SQL injection login bypass<br/>T1190 / T1078"]
    A3["3. Data-exfiltratie<br/>UNION SELECT patiëntdata<br/>T1005"]
    A4["4. Cloud pivot<br/>Managed Identity token<br/>T1552.005"]
    A5["5. Credential access<br/>Key Vault secret leak<br/>T1552.005"]
    A6["6. Lateral movement<br/>SQL met gestolen creds<br/>T1021"]
    A7["7. Privilege escalation<br/>Contributor-rol misbruik<br/>T1078.004"]
    A8["8. Impact<br/>Exfiltratie via Logic App<br/>T1537"]

    A1 --> A2 --> A3 --> A4 --> A5 --> A6 --> A7 --> A8

    classDef atk fill:#ffe0e0,stroke:#c0392b,stroke-width:2px;
    class A1,A2,A3,A4,A5,A6,A7,A8 atk;
```

Gemodelleerd naar de TTP's van **ALPHV/BlackCat** (MITRE groep G1006, CISA AA24-060A) — zie `docs/cti-report.md`.

---

## 5. Detectie-/SOC-flow (blue team)

Hoe elke aanvalsstap een Sentinel-detectie en incident-respons triggert.

```mermaid
flowchart LR
    subgraph ATK["Aanval (rood)"]
        P1["Phishing-login"]
        P2["SQL injection"]
        P3["Key Vault bulk access"]
        P4["Logic App exfil"]
    end

    subgraph DET["Sentinel KQL-detectie"]
        K1["01 AiTM / 02 Impossible travel"]
        K9["09 SQL injection attempt"]
        K7["07 Key Vault bulk secret"]
        K8["08 Logic App exfiltratie"]
    end

    subgraph IR["Incident Response (NIST SP 800-61r2)"]
        I1["Detectie & analyse"]
        I2["Containment<br/>containment.ps1"]
        I3["Eradication & recovery"]
    end

    P1 --> K1
    P2 --> K9
    P3 --> K7
    P4 --> K8
    K1 --> I1
    K9 --> I1
    K7 --> I1
    K8 --> I1
    I1 --> I2 --> I3

    classDef soc fill:#e0f0ff,stroke:#2980b9,stroke-width:2px;
    class K1,K9,K7,K8 soc;
```

---

## Export naar PNG (voor het rapport)

1. Open <https://mermaid.live>
2. Plak een diagramblok (de code tussen ` ```mermaid ` en ` ``` `)
3. Exporteer als PNG en plaats in `docs/rapport/afbeeldingen/`
