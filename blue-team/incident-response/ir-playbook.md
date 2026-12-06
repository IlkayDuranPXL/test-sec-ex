# Incident Response Playbook — PHANTOM-MED
## HealthBridge NV | NIST SP 800-61r2

**Incidenttype:** Geavanceerde aanval via AiTM-phishing + cloud lateral movement  
**Dreigingsactor:** PHANTOM-MED  
**Classificatie:** Kritiek — persoonsgegevens (patiënten) betrokken  
**NIST-fasen:** Preparation → Detection & Analysis → Containment → Eradication → Recovery → Post-Incident

---

## Fase 1 — Preparation (voor het incident)

| Maatregel | Status | Bewijs |
|---|---|---|
| Microsoft Sentinel actief met 10 KQL-detectieregels | ✓ | `blue-team/sentinel/kql-rules/` |
| App Service → Log Analytics diagnostics (HTTP + console) | ✓ | `infrastructure/bicep/modules/app-service.bicep` (diagnosticSettings) |
| Applicatie-security-logging (SECURITY_EVENT) | ✓ | `app/app.py` (`seclog`) |
| Managed Identity RBAC beperkt tot Reader | ✗ | Contributor toegekend — misconfiguratie (intentioneel) |
| PIM geconfigureerd voor hoge-privilege rollen | ✓ | `infrastructure/bicep/modules/sentinel.bicep` |
| NSG-regels per subnet | ✓ | `infrastructure/bicep/modules/network.bicep` |
| Phishing-bewustzijnstraining medewerkers | ✗ | Niet uitgevoerd vóór incident |

---

## Fase 2 — Detection & Analysis

### 2.1a App-laag kill-chain (gedemonstreerde aanval)

Dit is de keten die in de demo live wordt uitgevoerd; elke stap heeft detectie:

| Tijdstip | Regel | Signaal | Techniek | Severity |
|---|---|---|---|---|
| T+0h00 | `09_webapp_injection_attempt.kql` | reflected XSS op `/login?msg=` (AppServiceHTTPLogs) | T1190 / T1539 | High |
| T+0h02 | `09_webapp_injection_attempt.kql` | stored XSS-payload in `/notes` of `/announcement` (SECURITY_EVENT) | T1059.007 | High |
| T+0h05 | `09_webapp_injection_attempt.kql` | command injection op `/diagnostics` (`host=... && cat app.py`) | T1059 / T1190 | High |
| T+0h07 | `10_session_forgery_privilege_anomaly.kql` | admin-actie zonder voorafgaande `login_success` → vervalste sessie | T1078 (CWE-798) | High |
| T+0h08 | `06_managed_identity_imds_access.kql` | (optioneel) `/debug/token` → IMDS cloud-pivot | T1078.004 | Medium |

> Containment-trigger: zodra `10_session_forgery…` afgaat is het secret gecompromitteerd
> → **roteer onmiddellijk `app.secret_key`** (invalideert álle vervalste cookies).

### 2.1b Cloud lateral-movement (gemodelleerd scenario)

| Tijdstip | Regel | Techniek | Severity |
|---|---|---|---|
| T+0h00 | `01_aitm_phishing_signin.kql` | T1566.002 | High |
| T+0h15 | `02_impossible_travel.kql` | T1078 | Medium |
| T+1h30 | `03_service_principal_enumeration.kql` | T1526 | Medium |
| T+2h00 | `04_service_principal_credential_added.kql` | T1098.001 | High |
| T+2h30 | `05_pim_privilege_escalation.kql` | T1548.005 | High |
| T+3h00 | `06_managed_identity_imds_access.kql` | T1078.004 | Medium |
| T+3h15 | `07_keyvault_bulk_secret_access.kql` | T1552.005 | High |
| T+3h45 | `08_logic_app_exfiltration.kql` | T1537 | High |

### 2.2 Initiële triage — KQL-aanroepen in Sentinel

```kql
-- Overzicht van alle alerts in de incidenttijdlijn
SecurityAlert
| where TimeGenerated between (datetime(INCIDENT_START) .. datetime(INCIDENT_END))
| where AlertName has_any ("AiTM", "PIM", "AzureHound", "Key Vault", "Logic App")
| project TimeGenerated, AlertName, AlertSeverity, Entities
| order by TimeGenerated asc
```

### 2.3 Gecompromitteerde entiteiten bepalen

**Gebruiker:** bepaal via `01_aitm_phishing_signin.kql` → `UserPrincipalName`  
**IP-adressen:** via `SigninLogs` → verzamel alle `IPAddress` van de actor  
**Service principal:** via `04_service_principal_credential_added.kql` → `TargetSPId`  
**Logic App naam:** via `08_logic_app_exfiltration.kql` → `WorkflowName`

### 2.4 Scope van de datalekk bepalen

```kql
-- Welke secrets werden gelezen uit Key Vault?
AzureDiagnostics
| where ResourceType == "VAULTS" and OperationName == "SecretGet"
| where TimeGenerated between (datetime(INCIDENT_START) .. datetime(INCIDENT_END))
| project TimeGenerated, Resource, id_s, CallerIPAddress
| order by TimeGenerated asc
```

```kql
-- Welke blobs werden gedownload van Storage Account?
StorageBlobLogs
| where TimeGenerated between (datetime(INCIDENT_START) .. datetime(INCIDENT_END))
| where OperationName == "GetBlob"
| project TimeGenerated, AccountName, ObjectKey, CallerIpAddress, ResponseMd5
```

---

## Fase 3 — Containment

> Voer `blue-team/incident-response/containment.ps1` uit voor geautomatiseerde acties.

### 3.1 Korte termijn (< 1 uur na detectie)

- [ ] **`app.secret_key` roteren** — bij session forgery (alert `10_…`) is het hardcoded
  secret gelekt. Zet een nieuwe, willekeurige sleutel (Key Vault) en herstart de app →
  **alle vervalste én gestolen sessiecookies worden ongeldig** (snelste app-laag containment).

- [ ] **`/diagnostics` en `/debug/token` tijdelijk afsluiten** — blokkeer de RCE- en
  IMDS-endpoints (WAF-regel of route uitschakelen) tot de patch live is.

- [ ] **Entra ID-sessies intrekken** — alle actieve tokens van gecompromitteerd account  
  `Revoke-AzureADUserAllRefreshToken -ObjectId <UPN>`

- [ ] **Account uitschakelen**  
  `Update-MgUser -UserId <UPN> -AccountEnabled:$false`

- [ ] **NSG-regel toevoegen** — attacker-IP blokkeren op alle subnetten  
  Zie `containment.ps1` stap 3

- [ ] **Logic App uitschakelen** — exfil-kanaal stoppen  
  `Update-AzLogicApp -ResourceGroupName healthbridge-lab-rg -Name <naam> -State Disabled`

### 3.2 Middellange termijn (< 4 uur)

- [ ] **Backdoor-certificaat verwijderen** van service principal  
  Zie `containment.ps1` stap 4

- [ ] **PIM-rol deactiveren** die door aanvaller werd geactiveerd

- [ ] **Key Vault-toegangsbeleid aanpassen** — Managed Identity terug naar Reader

- [ ] **Managed Identity RBAC downgraden** van Contributor naar Reader

---

## Fase 4 — Eradication

- [ ] **XSS- en command-injection-kwetsbaarheden patchen** in `app/app.py`  
  Vervang directe string-interpolatie door geparameteriseerde queries

- [ ] **Alle Key Vault-secrets roteren**  
  Nieuw SQL-wachtwoord, nieuwe connection string

- [ ] **Alle actieve Logic Apps controleren** op onbekende HTTP-acties

- [ ] **AzureHound-enumeratiepad afsluiten**  
  Entra ID-rechten beperken: reader-only voor service principals

- [ ] **Managed Identity scope beperken**  
  Wijzig RBAC van Contributor naar een specifieke minimale rol

---

## Fase 5 — Recovery

- [ ] Account heractiveren na wachtwoordreset + MFA-herregistratie
- [ ] Nieuwe container-image bouwen en deployen (gepatchte versie)
- [ ] Sentinel-alerts opnieuw kalibreren (drempelwaarden aanpassen)
- [ ] Penetratietest uitvoeren om patch te valideren
- [ ] GDPR-melding voorbereiden (Art. 33) — 72 uur na vaststelling datalek

---

## Fase 6 — Post-Incident Activity

### 6.1 Tijdlijn (samenvatting)

| Fase | Tijdstip | Actie |
|---|---|---|
| AiTM-phishing mail verzonden | T+0h00 | GoPhish campagne |
| Slachtoffer klikt op link | T+0h05 | Evilginx2 onderschept sessie |
| Cookie-replay aanmelding | T+0h07 | Sentinel alert #1 |
| AzureHound enumeratie | T+1h30 | Sentinel alert #3 |
| Credential injection | T+2h00 | Sentinel alert #4 |
| PIM-escalatie | T+2h30 | Sentinel alert #5 |
| IMDS token-diefstal | T+3h00 | Sentinel alert #6 |
| Key Vault uitgelezen | T+3h15 | Sentinel alert #7 |
| Exfiltratie via Logic App | T+3h45 | Sentinel alert #8 |
| Containment voltooid | T+4h30 | `containment.ps1` uitgevoerd |

### 6.2 Verbeterpunten (Lessons Learned)

1. **Managed Identity over-privileged** → minimale RBAC-scope instellen
2. **XSS & command injection** in productieapp → output-escaping + CSP en veilige command-uitvoering verplicht stellen via code review
3. **Geen phishing-training** → simulaties plannen (kwartaal 1)
4. **Geen Conditional Access-beleid** → apparaatcompliantie en naamgebonden IP-ranges instellen
5. **Logic App monitoring ontbrak** → alert #8 aanvullen met inhoudsfilter op request-body-grootte

### 6.3 ISO 27001 & NIST-mapping

| Bevinding | ISO 27001 | NIST CSF |
|---|---|---|
| Geen phishing-training | A.7.2.2 | PR.AT-1 |
| Over-privileged RBAC | A.9.2.3 | PR.AC-4 |
| XSS / command injection | A.14.2.1 | PR.IP-2 |
| Geen Conditional Access | A.9.4.2 | PR.AC-3 |
| Ontbrekende Logic App-monitoring | A.12.4.1 | DE.CM-1 |
