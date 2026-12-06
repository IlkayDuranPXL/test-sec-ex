# Cyber Threat Intelligence Report — HealthBridge Scenario
**Team:** Burak, Ilkay, Ferre  
**Vak:** Security Expert — 3e Bachelor SNB, PXL Hogeschool  
**Datum:** december 2026  
**Classificatie:** TLP:WHITE (intern lab, publiek deelbaar)

---

## 1. Samenvatting

Dit CTI-rapport onderzoekt de dreiging die ten grondslag ligt aan het HealthBridge-aanvalsscenario. De aanvalsketen PHANTOM-MED is gemodelleerd naar gedocumenteerde TTP's van de ALPHV/BlackCat-ransomwaregroep, die in 2024 de Amerikaanse healthcare-organisatie **Change Healthcare** trof en 6 TB patiëntdata buitmaakte. Het doel van dit rapport is de link tussen theoretische lab-aanvallen en reële dreigingsactoren te documenteren, conform CTI-praktijk.

---

## 2. Dreigingsactor — ALPHV/BlackCat

| Attribuut | Waarde |
|-----------|--------|
| Naam | ALPHV, ook bekend als BlackCat / Noberus |
| Type | Ransomware-as-a-Service (RaaS) groep |
| Oorsprong | Russisch-sprekend, vermoedelijk voormalige REvil-leden |
| Sector focus | Healthcare, financiën, kritische infrastructuur |
| Motivatie | Financieel (losgeld + datadiefstal) |
| Eerste activiteit | November 2021 |
| MITRE ATT&CK groep | G1006 |

### Bekende aanvallen op de healthcare-sector
- **Change Healthcare (VS, februari 2024):** Initiële toegang via gestolen VPN-credentials zonder MFA. Diefstal van 6 TB patiëntdata. Systemen van 3.000+ ziekenhuizen offline. Publiek gedocumenteerd door CISA (AA24-060A).
- **Lehigh Valley Health Network (VS, 2023):** Patiëntfoto's gelekt na geweigerde betaling.
- **Patroon:** ALPHV richt zich specifiek op organisaties met verouderde authenticatie en over-geprivilegieerde service-accounts.

---

## 3. TTP-mapping — PHANTOM-MED vs. ALPHV

De PHANTOM-MED aanvalsketen is gemodelleerd naar de gedocumenteerde ALPHV-methoden:

| Fase | PHANTOM-MED aanval | ALPHV TTP | MITRE ATT&CK |
|------|-------------------|-----------|--------------|
| Initiële toegang | Evilginx2 phishing → credential diefstal | Gestolen VPN-credentials via phishing | T1566.002 — Spearphishing Link |
| Authenticatie bypass | SQL injection login bypass | Valid account misbruik | T1078 — Valid Accounts |
| Gegevenstoegang | SQL UNION SELECT patiëntdata | Data uit databases exfiltreren | T1005 — Data from Local System |
| Laterale beweging | Managed Identity token → Key Vault | Gebruik van cloud service credentials | T1078.004 — Cloud Accounts |
| Credential toegang | Key Vault secret leak (SQL-wachtwoord) | Credential dumping via cloud-APIs | T1552.005 — Cloud Instance Metadata API |
| Exfiltratie | Logic App HTTP-exfiltratie | Geëncrypteerde upload naar externe server | T1537 — Transfer Data to Cloud Account |
| Impact | Data-diefstal patiëntrecords | Dubbele afpersing (data + ransomware) | T1486 — Data Encrypted for Impact |

---

## 4. Indicators of Compromise (IoC-categorieën)

In een echte CTI-analyse worden specifieke IoCs gedeeld (IP-adressen, hashes, domeinen). Voor dit lab documenteren we de **IoC-categorieën** die relevant zijn voor healthcare-aanvallen op basis van publiek beschikbare CISA-rapporten:

| IoC-type | Voorbeeldcategorie | Bron |
|----------|-------------------|------|
| Domeinen | Phishing-domeinen die healthcare-portalen nabootsen | CISA AA24-060A |
| IP-adressen | C2-servers in Tor-exitnodes en bulletproof-hosting | CISA AA24-060A |
| Bestanden | Bestanden aangemaakt door ALPHV-encryptie-binary (`.alphv`-extensie) | CISA AA24-060A |
| Authenticatie-patronen | Inlogpogingen buiten kantooruren via VPN | Eigen detectie (KQL-regel 02) |
| Netwerk | Grote dataoverdrachten naar externe cloudopslag | Eigen detectie (KQL-regel 08) |

> **STIX 2.1 notatie** — In een productie-CTI-platform (OpenCTI, MISP) worden bovenstaande indicators als STIX-objecten opgeslagen en automatisch gekoppeld aan SIEM-detectieregels.

---

## 5. Koppeling met Sentinel-detectieregels

De 9 KQL-regels in `blue-team/sentinel/kql-rules/` zijn direct afgeleid van ALPHV TTP's:

| KQL-regel | Detecteert | ALPHV TTP |
|-----------|-----------|-----------|
| `01_aitm_phishing_signin.kql` | Verdachte OAuth-tokens na phishing | T1566.002 |
| `02_impossible_travel.kql` | Login vanuit twee landen tegelijk | T1078 |
| `07_keyvault_bulk_secret_access.kql` | Bulk-opvragen van Key Vault secrets | T1552.005 |
| `08_logic_app_exfiltration.kql` | Grote HTTP-calls vanuit Logic App | T1537 |
| `09_sql_injection_attempt.kql` | SQL-patronen in HTTP-logs | T1190 |

---

## 6. Risicobeoordeling voor HealthBridge

| Risico | Kans | Impact | CVSS-indicatie |
|--------|------|--------|----------------|
| SQL injection → patiëntdata | Hoog | Kritiek | 9.8 (CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H) |
| Session forgery via hardcoded secret | Hoog | Hoog | 8.1 |
| Managed Identity credential theft | Gemiddeld | Kritiek | 8.8 |
| Key Vault secret exfiltratie | Gemiddeld | Kritiek | 8.1 |
| IaC-misconfiguratie (Contributor RBAC) | Laag | Kritiek | 7.5 |

---

## 7. Remediatie-aanbevelingen (CTI-gedreven)

Gebaseerd op CISA Advisory AA24-060A en ALPHV TTP-analyse:

1. **MFA verplichten** op alle externe toegangspunten — ALPHV misbruikt consequent afwezigheid van MFA
2. **Parameterized queries** — SQL injection is de meest gebruikte initiële toegangsmethode op webapplicaties
3. **Least privilege RBAC** — Managed Identity mag nooit Contributor-rol hebben; gebruik een custom rol
4. **Key Vault access policies** beperken tot exact benodigde secrets per applicatie
5. **Secret rotation** — roteer database-wachtwoorden elke 90 dagen; sla op in Key Vault, nooit in code

---

## 8. Gebruikte CTI-bronnen

- CISA Advisory AA24-060A — *StopRansomware: ALPHV Blackcat* (2024)
- MITRE ATT&CK — Group G1006 (ALPHV/BlackCat)
- Microsoft Threat Intelligence — *ALPHV BlackCat affiliate targeting healthcare* (2024)
- HHS Office of Information Security — *Healthcare Sector Cybersecurity* (2024)
- STIX 2.1 standaard (OASIS)
