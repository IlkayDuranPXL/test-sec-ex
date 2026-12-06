# ISO/IEC 27001 — Controlemapping HealthBridge

Koppeling van de HealthBridge-bevindingen en -maatregelen aan ISO/IEC 27001:2022
(Annex A) en, ter referentie, het NIST Cybersecurity Framework. Het doel is te tonen
dat elke technische keuze aansluit bij een erkende beheersmaatregel.

> Annex A van ISO 27001:2022 telt 93 controls in 4 thema's: **A.5 Organisatorisch**,
> **A.6 Mensen**, **A.7 Fysiek**, **A.8 Technologisch**.

---

## 1. Bevindingen → ISO 27001-controls

| Bevinding (zie eindrapport §5) | ISO 27001:2022 control | NIST CSF |
|--------------------------------|------------------------|----------|
| V1 Command injection (RCE) | A.8.28 Secure coding; A.8.26 Application security requirements | PR.IP-2 |
| V2/V3 Reflected & stored XSS | A.8.28 Secure coding; A.8.26 | PR.IP-2 |
| V4 Cookie zonder HttpOnly | A.8.26 Application security requirements | PR.DS-2 |
| V5 Hardcoded session secret | A.8.24 Gebruik van cryptografie; A.5.17 Authenticatie-informatie | PR.AC-1 |
| V6 Zwakke wachtwoord-hashing (MD5) | A.8.24 Gebruik van cryptografie | PR.AC-1 |
| V7 Over-privileged Managed Identity | A.8.2 Bevoorrechte toegangsrechten; A.5.15 Toegangsbeheer | PR.AC-4 |
| Geen MFA / Conditional Access | A.8.5 Beveiligde authenticatie | PR.AC-7 |
| Key Vault te brede toegang | A.8.2 Bevoorrechte toegangsrechten | PR.AC-4 |

---

## 2. Maatregelen → ISO 27001-controls

| Maatregel in het project | ISO 27001:2022 control | NIST CSF |
|--------------------------|------------------------|----------|
| DevSecOps-pipeline (Gitleaks/Semgrep/Trivy/ZAP/Checkov) | A.8.28 Secure coding; A.8.29 Security testing in dev & acceptance | PR.IP-2 / DE.CM-8 |
| Secrets in Key Vault i.p.v. code | A.8.24 Cryptografie; A.5.17 Authenticatie-informatie | PR.AC-1 |
| Microsoft Sentinel + KQL-detecties | A.8.15 Logging; A.8.16 Monitoring | DE.CM-1 / DE.AE-2 |
| NIST IR-playbook + containment | A.5.24–A.5.26 Incidentbeheer | RS.RP-1 / RS.MI-2 |
| Least-privilege RBAC + PIM | A.8.2 Bevoorrechte toegang; A.5.18 Toegangsrechten | PR.AC-4 |
| STRIDE threat modeling | A.8.27 Veilige systeemarchitectuur; A.5.8 Informatiebeveiliging in projectbeheer | ID.RA-1 |
| Threat intelligence (CTI-rapport) | A.5.7 Threat intelligence | ID.RA-2 |
| Bicep IaC + Checkov | A.8.9 Configuratiebeheer | PR.IP-1 |
| HTTPS afdwingen, veilige cookies | A.8.24 Cryptografie; A.8.20 Netwerkbeveiliging | PR.DS-2 |

---

## 3. PDCA — continue verbetering

| Fase | Toepassing in HealthBridge |
|------|---------------------------|
| **Plan** | Threat model (STRIDE), CTI, security requirements |
| **Do** | Kwetsbare app + Azure-infra + pipeline gebouwd |
| **Check** | Pipeline-scans, ZAP-scan, Sentinel-detecties |
| **Act** | Remediatierapport, IR lessons learned, hardening-aanbevelingen |

---

## 4. Opmerking over reikwijdte

Dit is een **lab-mapping** voor een onderwijsopdracht, geen formele ISO 27001-certificering.
De controls zijn geselecteerd op directe relevantie voor het HealthBridge-scenario; een
volledige ISMS-implementatie (A.5-A.8 integraal, risicobehandelplan, Verklaring van
Toepasselijkheid) valt buiten de scope.
