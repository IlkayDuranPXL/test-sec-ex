# Eindrapport — HealthBridge Security Assessment

**Vak:** Security Expert — 3e Bachelor Systeem- & Netwerkbeheer, PXL Hogeschool
**Team:** Burak, Ilkay, Ferre
**Datum:** december 2026
**Live app:** <https://healthbridge-lab-app.azurewebsites.net>
**GitHub-repository:** *(vul in: `https://github.com/<team>/healthbridge-security`)*
**Video-opname demo:** *(vul in: link naar de pre-recorded demo)*

---

## Inhoudsopgave

1. Scenario en context
2. Scope
3. Infrastructuur- en architectuurschema
4. Aanpak en gebruikte tools
5. Security-aspecten en toegepaste concepten
6. Resultaten en bevindingen
7. Remediatie
8. Lessons learned en aanbevelingen
9. Groepsreflectie
10. Persoonlijke en technische reflectie
11. Toepasbaarheid in toekomstige context
12. Bijlagen

---

## 1. Scenario en context

**HealthBridge NV** is een fictief Belgisch zorgbedrijf met een online patiëntenportaal dat volledig in Microsoft Azure draait. Zorgorganisaties zijn een van de meest aangevallen sectoren: ze verwerken gevoelige persoonsgegevens (bijzondere categorie onder de AVG/GDPR), hebben vaak verouderde systemen en kunnen zich geen downtime veroorloven. Precies die combinatie maakt ze aantrekkelijk voor ransomwaregroepen.

Wij hebben voor HealthBridge een volledig security-assessment opgezet dat de **hele keten** demonstreert: van een kwetsbare webapplicatie en cloud-misconfiguraties, over een geautomatiseerde DevSecOps-pipeline, tot SIEM-detectie met Microsoft Sentinel en een incident-responseplan.

Het aanvalsscenario — codenaam **PHANTOM-MED** — is geen willekeurige verzameling trucjes, maar is gemodelleerd naar de gedocumenteerde werkwijze van de **ALPHV/BlackCat**-ransomwaregroep (MITRE ATT&CK groep G1006), die in februari 2024 de Amerikaanse zorgverlener Change Healthcare trof en 6 TB patiëntdata buitmaakte (CISA Advisory AA24-060A). Daardoor is het scenario realistisch en CTI-onderbouwd in plaats van hypothetisch.

**Aanvalsketen in één zin:** phishing → SQL injection op het portaal → credential- en datadiefstal → pivot naar de Azure-cloud via een over-privileged Managed Identity → Key Vault secret leak → exfiltratie.

---

## 2. Scope

**In scope:**
- De HealthBridge Flask-webapplicatie (met bewust ingebouwde OWASP Top 10-kwetsbaarheden: A02, A03, A05).
- De Azure-infrastructuur als Infrastructure-as-Code (Bicep): App Service, Azure SQL, Key Vault, Storage, VNet/NSG, Log Analytics + Sentinel.
- De DevSecOps-pipeline (GitHub Actions) met vijf security-scanners.
- Blue team: 9 Sentinel KQL-detectieregels + workbook + NIST incident-responseplan.
- Red team: aanvalsscripts en phishing-configuraties voor **laboratoriumgebruik**.
- Documentatie: CTI-rapport, threat model (STRIDE), remediatierapport, AI-log, reflectie.

**Buiten scope:**
- Productiegegevens of echte patiëntdata (alles is fictief/gegenereerd).
- Aanvallen op systemen buiten onze eigen Azure resource group.
- Live AiTM-phishing tegen echte gebruikers (Evilginx2/GoPhish zijn als configuratie/theorie uitgewerkt, niet live uitgevoerd tegen derden).

**Ethische kadering:** alle aanvalstechnieken zijn uitgevoerd in een geïsoleerde labomgeving op onze eigen studentensubscriptie, uitsluitend tegen eigen resources, met als doel detectie en remediatie aan te tonen.

---

## 3. Infrastructuur- en architectuurschema

De volledige, renderbare schema's staan in [`docs/schemas/README.md`](../schemas/README.md). Hieronder de twee kernschema's.

### 3.1 Infrastructuurschema (Azure-topologie)

```mermaid
flowchart TB
    Internet([Internet / Gebruiker])
    subgraph RG["Resource Group: healthbridge-lab-rg"]
        subgraph VNET["VNet 10.0.0.0/16"]
            APP["App Service (B1)<br/>Flask + Managed Identity"]
            SQL["Azure SQL<br/>patiëntgegevens"]
        end
        ACR["Container Registry"]
        KV["Key Vault"]
        ST["Storage Account"]
        LAW["Log Analytics"]
        SENT["Microsoft Sentinel"]
    end
    Internet -->|HTTPS 443| APP
    APP -->|pull| ACR
    APP -->|MI token| KV
    APP -->|Private Endpoint| SQL
    APP -.logs.-> LAW
    KV -.logs.-> LAW
    SQL -.logs.-> LAW
    LAW --> SENT
```

De infrastructuur is gesegmenteerd in drie subnets (apps / backend / management), elk met een eigen Network Security Group. Alleen HTTPS (443) is inbound toegestaan op het apps-subnet; de database zit achter een private endpoint in het backend-subnet.

### 3.2 Architectuurschema (applicatie + datastromen)

```mermaid
flowchart LR
    U([Browser]) -->|HTTPS| R1["/login — A03 SQLi"]
    U -->|HTTPS| R2["/search — A03 SQLi"]
    R1 --> R3["Session — A02 hardcoded secret"]
    R1 --> DB[(users + patients)]
    R2 --> DB
    R3 -.cookie.-> U
    R1 --> MI["Managed Identity"] --> KV["Key Vault"] --> DB
```

> De rood gemarkeerde routes bevatten de intentionele kwetsbaarheden. Zie `docs/schemas/README.md` voor het pipeline-schema, het volledige aanvalspad (PHANTOM-MED) en de SOC-/detectieflow.

---

## 4. Aanpak en gebruikte tools

Wij hanteerden een **red team / blue team / DevSecOps**-benadering, zodat zowel aanval, detectie als preventie aan bod komen.

| Fase | Aanpak | Tools |
|------|--------|-------|
| 1. Threat modeling | STRIDE-analyse vóór de bouw, om scope en aanvalspaden te bepalen | STRIDE, MITRE ATT&CK |
| 2. CTI | Scenario koppelen aan een reële dreigingsactor | CISA-advisories, MITRE ATT&CK G1006 |
| 3. Infrastructuur | Azure uitrollen als code | Bicep, Azure CLI |
| 4. Kwetsbare app | OWASP Top 10 intentioneel inbouwen | Python/Flask, Docker |
| 5. Red team | Aanvalsketen scripten | Evilginx2, AzureHound, flask-unsign, PowerShell |
| 6. DevSecOps | Kwetsbaarheden shift-left detecteren | GitHub Actions, Gitleaks, Semgrep, Trivy, OWASP ZAP, Checkov |
| 7. Blue team | Detectie + respons | Microsoft Sentinel (KQL), NIST SP 800-61r2 |
| 8. Remediatie | Fixes + verificatie tegen de pipeline | OWASP, CIS Benchmarks |

**Automatisatie** staat centraal: de volledige security-scan draait bij elke `git push`, de infrastructuur is volledig reproduceerbaar via één Bicep-deployment, en containment is gescript (`containment.ps1`).

---

## 5. Security-aspecten en toegepaste concepten

Dit project koppelt vijf cursusdomeinen expliciet aan het scenario:

- **Cyber Threat Intelligence (CTI):** het PHANTOM-MED-scenario is gemapt op de TTP's van ALPHV/BlackCat. IoC-categorieën en STIX 2.1-notatie zijn gedocumenteerd en gekoppeld aan de detectieregels. → `docs/cti-report.md`
- **Cyber Threat Modeling (CTM):** een volledige STRIDE-analyse met CVSS-scores en een uitgeschreven attack path. → `docs/threat-model.md`
- **Application Security (AppSec):** OWASP Top 10 A02 (Cryptographic Failures), A03 (Injection) en A05 (Security Misconfiguration) zijn bewust ingebouwd en aantoonbaar gedetecteerd én geremedieerd.
- **Security Operations (SecOps):** 9 Sentinel KQL-regels dekken de volledige kill chain, aangevuld met een workbook en een NIST-incident-responseplan.
- **DevSecOps:** een pipeline met SAST, SCA, secrets-, DAST- en IaC-scanning die deployment blokkeert bij HIGH/CRITICAL-bevindingen.

**Frameworks en standaarden die zichtbaar verwerkt zijn:** MITRE ATT&CK (9 technieken), OWASP Top 10 2021, NIST SP 800-61r2, STRIDE, CIS Azure Benchmarks en **ISO/IEC 27001:2022** (Annex A-controls gekoppeld aan elke maatregel — zie `docs/iso27001-mapping.md`).

---

## 6. Resultaten en bevindingen

De pipeline en handmatige analyse leverden zes kernbevindingen op:

| ID | Scanner | Locatie | Kwetsbaarheid | CVSS | MITRE/OWASP |
|----|---------|---------|---------------|------|-------------|
| F-01 | Semgrep + ZAP | `app.py:69` | SQL Injection — login bypass | 9.8 | A03 / T1190 |
| F-02 | Semgrep + ZAP | `app.py:106` | SQL Injection — datadump | 9.8 | A03 / T1190 |
| F-03 | Semgrep + Gitleaks | `app.py:16` | Hardcoded Flask secret_key | 8.1 | A02 / CWE-798 |
| F-04 | Checkov | `infrastructure/bicep/` | Key Vault soft delete uit | 6.5 | CKV_AZURE_131 |
| F-05 | Checkov | `infrastructure/bicep/` | App Service zonder HTTPS-only | 7.5 | CKV_AZURE_189 |
| F-06 | Manueel | `main.bicep:71` | Managed Identity Contributor op RG | 8.8 | T1078.004 |

**Aangetoonde aanvallen (reproduceerbaar in de demo):**
1. **SQL injection login bypass** — `' OR '1'='1' --` omzeilt authenticatie volledig.
2. **SQL injection datadump** — UNION-injectie dumpt de volledige users/patients-tabel.
3. **Flask session forgery** — met het gelekte secret `healthbridge2024` wordt via `flask-unsign` een admin-sessie geforged zonder wachtwoord.
4. **Cloud pivot (theorie + script)** — Managed Identity token → Key Vault secret → SQL-connectie.

Elke aanval triggert een bijbehorende Sentinel-detectieregel (zie SOC-flow in `docs/schemas/README.md`).

---

## 7. Remediatie

Voor elke bevinding is een concrete fix uitgewerkt en geverifieerd tegen de pipeline (volledig in `docs/remediatie-rapport.md`). Samengevat:

| Bevinding | Fix |
|-----------|-----|
| SQL Injection | Geparametriseerde queries (`cursor.execute(..., (param,))`) |
| Hardcoded secret | `os.environ.get('FLASK_SECRET_KEY')` + opslag in Key Vault |
| Over-privileged identity | Reader + specifieke data-rollen i.p.v. Contributor |
| Key Vault soft delete | `enableSoftDelete` + `enablePurgeProtection` |
| HTTPS-only | `httpsOnly: true` op App Service |

**Pipeline-impact:** vóór de fixes blokkeert de security gate de deployment (Gitleaks/Semgrep/ZAP/Checkov FAIL); ná de fixes slagen alle scans en wordt deployment toegestaan. Dit demonstreert de DevSecOps-cyclus **detecteer → blokkeer → fix → herbevestig**.

---

## 8. Lessons learned en aanbevelingen

**Aanbevelingen voor een echte HealthBridge-omgeving (CTI-gedreven, op basis van CISA AA24-060A):**
1. **MFA verplichten** op alle externe toegangspunten — ALPHV misbruikt consequent de afwezigheid van MFA.
2. **Parameterized queries overal** — SQL injection blijft de meest voorkomende initiële toegang op webapplicaties.
3. **Least privilege RBAC** — een Managed Identity mag nooit Contributor hebben.
4. **Key Vault-toegang** beperken tot exact de benodigde secrets per applicatie.
5. **Secret rotation** elke 90 dagen, met secrets uitsluitend in Key Vault, nooit in code.
6. **Shift-left security** — de pipeline voorkomt dat kwetsbare code überhaupt in productie komt.

**Lessons learned (technisch):**
- Azure App Service biedt het Managed Identity token niet via het klassieke IMDS-endpoint (`169.254.169.254`) maar via een intern `IDENTITY_ENDPOINT` — cloud-security werkt in de praktijk vaak anders dan de documentatie suggereert.
- De studentensubscriptie had onverwachte Azure Policy-beperkingen (geblokkeerde regio's, quota). We leerden actieve policies op te vragen (`az policy assignment list`) en de architectuur aan beschikbare quota aan te passen.
- Een DevSecOps-aanpak (kwetsbaarheden detecteren vóór deployment) is minstens even waardevol als live exploitatie.

---

## 9. Groepsreflectie

**Wat ging goed:**
- De kwetsbare app werkt exact zoals bedoeld en is reproduceerbaar op de live Azure-omgeving.
- De STRIDE-analyse vooraf hield de scope scherp en leverde de aanvalspaden op vóór we bouwden.
- De pipeline is volledig geautomatiseerd — bij elke push draait de complete security-scan.
- De taakverdeling werkte: ieder had een duidelijk eigenaarschap, documentatie en demo deden we samen.

**Wat kan beter:**
- We startten te sterk op live cloud-exploitatie (IMDS token theft); een vroegere focus op de DevSecOps-aanpak had tijd bespaard.
- Een consistentere test-omgeving (PostgreSQL i.p.v. SQLite-fallback) zou verschillen tussen lokaal en Azure hebben weggenomen.
- Voor een echte live AiTM-demo hadden we een eigen VPS met GoPhish + Evilginx2 willen opzetten.

**Taakverdeling:**

| Onderdeel | Verantwoordelijke |
|-----------|------------------|
| Azure infrastructuur (Bicep) + Flask-app + pipeline | Ilkay |
| Red team scripts + threat model (STRIDE) | Burak |
| KQL-detectieregels + IR-playbook | Ferre |
| Documentatie + demo-guide | Samen |

---

## 10. Persoonlijke en technische reflectie (±1 pagina)

Dit project heeft ons geleerd dat security pas betekenis krijgt wanneer aanval, detectie en preventie samen bekeken worden. Een geïsoleerde SQL injection is een trucje; dezelfde injectie als **eerste stap in een keten** die eindigt bij patiëntdata in de cloud, maakt de impact pas echt tastbaar. Door het scenario aan een reële dreigingsactor (ALPHV/BlackCat) te koppelen, kregen onze technische keuzes een duidelijke "waarom".

**Technisch** was de grootste eye-opener het verschil tussen theorie en praktijk in de cloud. Dat Azure App Service het Managed Identity token via een eigen endpoint aanbiedt in plaats van het bekende IMDS-adres, dwong ons om documentatie kritisch te lezen en zelf te verifiëren in plaats van aannames te doen. Ook het omgaan met Azure Policy-beperkingen op de studentensubscriptie leerde ons dat infrastructuur altijd binnen reële randvoorwaarden valt.

**Over AI-gebruik:** we gebruikten Claude (via Claude Code) voor boilerplate (Bicep-modules, Flask-routes, KQL), consistente MITRE-mapping en foutanalyse. Cruciaal: we hebben alle AI-output zelf gecontroleerd op juistheid en security-implicaties, en de security-relevante keuzes (CVSS-scores, verificatie van injecties, labscope) zelf gevalideerd. AI versnelde het werk, maar de verantwoordelijkheid en validatie bleven bij het team — dat is precies de houding die je als security-professional nodig hebt. Het volledige logboek staat in `docs/ai-log.md`.

**Persoonlijk** nemen we mee dat gestructureerd werken (eerst threat model, dan bouwen, dan testen) het verschil maakt tussen een losse verzameling scripts en een coherent assessment.

---

## 11. Toepasbaarheid in toekomstige context

De aanpak is direct overdraagbaar naar een professionele context:
- De **DevSecOps-pipeline** is een herbruikbaar template voor elk project: security-scanning als verplichte gate vóór deployment.
- De **STRIDE + CTI-methode** (modelleren op een reële actor) is toepasbaar op elk risico-assessment.
- De **Sentinel KQL-regels + NIST IR-playbook** vormen een startpunt voor een echte SOC-detectie- en responscapaciteit.
- Als **Infrastructure-as-Code** is de volledige omgeving reproduceerbaar, auditbaar en versioneerbaar — essentieel voor compliance (AVG/GDPR, ISO 27001).

Kortom: dit lab is een miniatuurversie van wat een security-engineer of SOC-analist dagelijks doet, en de artefacten zijn herbruikbaar in stage en werkveld.

---

## 12. Bijlagen

| Document | Pad |
|----------|-----|
| Schema's (infra, architectuur, pipeline, attack path, SOC) | `docs/schemas/README.md` |
| CTI-rapport | `docs/cti-report.md` |
| Threat model (STRIDE + CVSS) | `docs/threat-model.md` |
| ISO 27001-mapping (Annex A) | `docs/iso27001-mapping.md` |
| Remediatierapport | `docs/remediatie-rapport.md` |
| AI-log | `docs/ai-log.md` |
| Reflectie | `docs/reflectie.md` |
| Demo-gids | `docs/demo-guide.md` |
| Incident Response Playbook | `blue-team/incident-response/ir-playbook.md` |

> **Screenshots:** plaats demo-screenshots (pipeline-run, SQL injection, Sentinel-alert, geforgede sessie) in `docs/rapport/afbeeldingen/` en verwijs ernaar in de PDF-versie van dit rapport.

---

*Dit rapport is bedoeld als het centrale document (±10 pagina's excl. bijlagen). Exporteer naar PDF voor indiening via Blackboard, met de Mermaid-schema's als PNG ingevoegd.*
