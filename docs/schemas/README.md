# Schema's — Infrastructuur, Architectuur en Aanvalsstroom

Mermaid-diagrammen van de HealthBridge-omgeving. GitHub rendert deze automatisch.

---

## 1. Infrastructuurschema (Azure)

```mermaid
flowchart TB
    user([Gebruiker / Browser])
    attacker([Aanvaller])

    subgraph Azure["Microsoft Azure — resource group healthbridge-lab-rg"]
        app["App Service<br/>Flask-portaal<br/>(System-assigned Managed Identity)"]
        kv["Key Vault<br/>sql-connection-string"]
        sql[("Azure SQL<br/>patiëntgegevens")]
        stg["Storage Account"]
        law["Log Analytics Workspace"]
        sent["Microsoft Sentinel<br/>10 KQL-regels + workbook"]
    end

    user -- HTTPS --> app
    attacker -- "XSS / command injection" --> app
    app -- "Managed Identity" --> kv
    app -- "connection string" --> sql
    app --> stg
    app -- logs --> law
    law --> sent
    kv -- diagnostic logs --> law
```

---

## 2. Applicatie-architectuur (routes & kwetsbaarheden)

```mermaid
flowchart LR
    subgraph Publiek["Publieke pagina's"]
        home["/ home"]
        about["/over-ons"]
        team["/onze-team"]
        contact["/contact"]
        login["/login<br/>⚠ reflected XSS (msg)"]
    end

    subgraph Portaal["Afgeschermd portaal (sessie vereist)"]
        dash["/dashboard"]
        search["/search"]
        appts["/appointments"]
        notes["/notes<br/>⚠ stored XSS"]
        ann["/announcement<br/>⚠ stored XSS (banner)"]
        diag["/diagnostics<br/>⚠ command injection"]
    end

    db[("SQLite / Azure SQL<br/>⚠ MD5-hashes")]

    login -- "login (MD5-vergelijk)" --> dash
    home --> login
    dash --> search & appts & notes & ann & diag
    search --> db
    diag -- "subprocess(shell=True)" --> db
    notes --> db
    ann --> db

    classDef vuln fill:#fde8e8,stroke:#b4322b,color:#b4322b;
    class login,notes,ann,diag,db vuln;
```

---

## 3. Aanvalsstroom — PHANTOM-MED kill-chain

De doorgetrokken lijn is de **gedemonstreerde** keten (demo stopt bij de admin-overname);
de gestippelde takken zijn **gemodelleerd en gedocumenteerd** (CTI + remediatie), maar
vallen buiten de live demo.

```mermaid
flowchart TD
    A["1. Reflected XSS op /login<br/>(ZAP-bevinding)"] --> B["2. Session-cookie van<br/>slachtoffer onderschept<br/>T1539"]
    B --> C["3. Sessieovername<br/>zonder wachtwoord<br/>T1550.004"]
    C --> D["4. Command injection op<br/>/diagnostics → RCE<br/>T1059"]
    D --> E["5. Source disclosure:<br/>cat app.py → hardcoded secret<br/>CWE-798"]
    E --> F["6. Session forgery →<br/>admin zonder wachtwoord<br/>T1078"]

    D -.-> G["Gemodelleerd: dump users-tabel<br/>+ MD5 kraken<br/>T1555 / T1110.002"]
    D -.-> H["Gemodelleerd: Managed Identity<br/>token via IDENTITY_ENDPOINT<br/>T1552.005"]
    H -.-> I["Key Vault secret +<br/>cloud pivot<br/>T1078.004"]

    classDef app fill:#e3f3f4,stroke:#0b5d66,color:#0b5d66;
    classDef cloud fill:#fde8e8,stroke:#b4322b,color:#b4322b;
    classDef model fill:#f5f5f5,stroke:#999,color:#555,stroke-dasharray:4 3;
    class A,B,C,D,E,F app;
    class G,H model;
    class I cloud;
```

---

## 4. DevSecOps-pipeline (shift-left)

```mermaid
flowchart LR
    push([git push]) --> gl["Gitleaks<br/>secrets"]
    push --> sg["Semgrep<br/>SAST"]
    push --> tr["Trivy<br/>SCA/container"]
    push --> zap["OWASP ZAP<br/>DAST"]
    push --> cv["Checkov<br/>IaC"]
    gl & sg & tr & zap & cv --> gate{"Security gate<br/>HIGH/CRITICAL?"}
    gate -- ja --> block["⛔ Deployment geblokkeerd"]
    gate -- nee --> deploy["✅ Deploy naar Azure"]
```

---

## 5. Detectie & respons (blue team)

```mermaid
flowchart LR
    logs["App- & Azure-logs"] --> law["Log Analytics"]
    law --> rules["Sentinel KQL-regels<br/>(incl. 09 web-app injection)"]
    rules --> alert["Alert"]
    alert --> ir["NIST IR-playbook"]
    ir --> cont["containment.ps1<br/>(sessies/secret roteren)"]
    cont --> rec["Recovery-checklist"]
```
