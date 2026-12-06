# Opname-draaiboek — HealthBridge demo-video

**Team:** Burak, Ilkay, Ferre
**Doel:** een vlotte, downloadbare schermopname van de praktische demo (±8–10 min)
**Live app:** <https://healthbridge-lab-app.azurewebsites.net/> ✅ online (laatst gecheckt: 2026-12-06, HTTP 200)

> Dit draaiboek vult `docs/demo-guide.md` aan: de demo-guide geeft de inhoud en narratie, dit draaiboek geeft de **opnamevolgorde, timing en schermacties** zodat de video in één keer goed zit.

---

## 0. Voorbereiding (vóór je opname start)

**Opnametool:** OBS Studio (gratis) of Windows + G (Xbox Game Bar). Neem op in 1080p.

**Open klaar in aparte tabs/vensters (zodat je tijdens opname alleen hoeft te wisselen):**
- [ ] Browser-tab 1: <https://healthbridge-lab-app.azurewebsites.net/>
- [ ] Browser-tab 2: GitHub → repo → tab **Actions** → meest recente (rode) run
- [ ] Browser-tab 3: `docs/cti-report.md` (TTP-tabel)
- [ ] Browser-tab 4: `docs/remediatie-rapport.md`
- [ ] Azure Portal → Sentinel → Logs, met een KQL-query klaar
- [ ] Terminal met `flask-unsign` geïnstalleerd (`pip install flask-unsign`)
- [ ] Editor open op `app/app.py` (regels 16, 69, 106 zichtbaar)

**Geluid:** neem met microfoon op en spreek de narratie in (mondelinge toelichting). Zet systeemgeluid/notificaties uit. Sluit e-mail, Teams, Discord.

**Tip:** doe eerst één droge doorloop zonder opname. Reset daarna de app-sessie (logout / incognito).

---

## Scene-overzicht (totaal ±9 min)

| Scene | Inhoud | Scherm | Duur |
|-------|--------|--------|------|
| 1 | Intro + architectuur | Schema (schemas/README.md) | 1:00 |
| 2 | CTI-koppeling ALPHV | cti-report.md | 1:00 |
| 3 | Normale login | live app | 0:30 |
| 4 | SQL injection login bypass | live app + app.py:69 | 1:30 |
| 5 | SQL injection data dump | live app | 1:00 |
| 6 | Flask session forgery | terminal + DevTools | 2:00 |
| 7 | DevSecOps-pipeline | GitHub Actions | 1:30 |
| 8 | Sentinel-detectie + remediatie | Azure + remediatie-rapport.md | 1:00 |

---

## Scene 1 — Intro + architectuur (1:00)

**Scherm:** architectuurschema uit `docs/schemas/README.md`.
**Narratie:**
> "HealthBridge is een fictief Belgisch zorgbedrijf met een patiëntenportaal in Azure. Flask-app op App Service, SQL-database, Key Vault voor secrets, Sentinel voor monitoring. We hebben bewust twee fouten ingebouwd: kwetsbare app-code en een Managed Identity met te veel rechten. Dit is ons aanvalsscenario PHANTOM-MED."

**Actie:** wijs met de muis de App Service, Key Vault en Sentinel aan in het schema.

---

## Scene 2 — CTI-koppeling (1:00)

**Scherm:** `docs/cti-report.md`, TTP-mappingtabel (sectie 3).
**Narratie:**
> "Dit scenario is niet verzonnen. We modelleerden het naar ALPHV/BlackCat — de groep achter de Change Healthcare-breach in 2024, 6 terabyte patiëntdata. CISA documenteerde hun technieken in advisory AA24-060A. Elke stap in onze demo komt overeen met een MITRE ATT&CK-techniek die zij echt gebruikten."

**Actie:** scroll traag door de TTP-tabel.

---

## Scene 3 — Normale login (0:30)

**Scherm:** live app.
**Actie:** login met `admin` / `admin123`, toon het dashboard, logout.
**Narratie:**
> "Eerst de app zoals bedoeld: inloggen met geldige gegevens werkt normaal."

---

## Scene 4 — SQL injection: login bypass (1:30)

**Scherm:** live app, login-formulier. Daarna even naar `app.py:69`.
**Actie:**
- Username: `' OR '1'='1' --`
- Password: `wat dan ook`
- → ingelogd zonder geldig wachtwoord.

**Narratie:**
> "De code bouwt de query met string-concatenatie. Mijn input maakt er `... WHERE username = '' OR '1'='1' --` van. De dubbele streepjes commenten de wachtwoordcheck weg, en één-is-één is altijd waar. Ik ben binnen zonder wachtwoord. Dit is OWASP A03, Injection — CVSS 9.8."

**Actie:** wissel kort naar `app.py:69` en wijs de f-string-query aan.

---

## Scene 5 — SQL injection: data dump (1:00)

**Scherm:** live app, zoekpagina.
**Actie:**
- Zoek: `' OR '1'='1` → alle patiëntrecords verschijnen.
- Zoek: `' UNION SELECT username,password,3,4,5 FROM users--` → gebruikersnamen + wachtwoorden in plaintext.

**Narratie:**
> "Dezelfde fout op de zoekfunctie. Eerst dump ik alle patiëntdata. Dan combineer ik met UNION SELECT de gebruikerstabel — alle wachtwoorden in plaintext. Dit is de data-exfiltratiestap uit het ALPHV-draaiboek."

---

## Scene 6 — Flask session forgery (2:00)

**Scherm:** terminal + browser DevTools (Application → Cookies).
**Actie:**
1. Login normaal als `dr.peeters` / `Peeters!456`. Kopieer de `session`-cookie.
2. Terminal:
   ```bash
   flask-unsign --decode --cookie '<cookie>'
   flask-unsign --sign --secret 'healthbridge2024' --cookie '{"user": "admin", "_fresh": true}'
   ```
3. Plak de geforgede cookie in DevTools → refresh → ingelogd als admin.

**Narratie:**
> "De pipeline vond ook een hardcoded session secret: healthbridge2024. Daarmee kan ik elke sessie vervalsen. Ik decodeer mijn eigen cookie, signeer een nieuwe die zegt dat ik admin ben met het gestolen secret, plak die in de browser — en ik ben admin zonder het admin-wachtwoord ooit te kennen. Dit is OWASP A02, Cryptographic Failures."

---

## Scene 7 — DevSecOps-pipeline (1:30)

**Scherm:** GitHub → Actions → recente (rode) run.
**Actie:** klik door de 5 jobs; toon de Semgrep- en Gitleaks-bevindingen.
**Narratie:**
> "Hier zie je waarom we die kwetsbaarheden al kenden: onze pipeline draait bij elke push. Vijf scanners — Gitleaks voor secrets, Semgrep voor SAST, Trivy voor CVE's, Checkov voor de Azure-infrastructuur, en ZAP voor DAST op de draaiende app. Gitleaks vond het secret op regel 16, Semgrep de SQL injection op regel 69. De security gate blokkeert deployment zolang er één rood is. Dat is shift-left: fouten vinden vóór productie."

---

## Scene 8 — Sentinel-detectie + remediatie (1:00)

**Scherm:** Azure → Sentinel → Logs (KQL-regel 09), daarna `docs/remediatie-rapport.md`.
**Narratie:**
> "En als zoiets tóch live zou staan: Sentinel detecteert het. Hier regel 09, die SQL-injectiepatronen in de HTTP-logs herkent. Van alert tot geautomatiseerde containment. Tot slot de remediatie: SQL injection los je op met één geparametriseerde query, het secret verhuist naar Key Vault. Push die fix en de hele pipeline wordt groen — deployment toegestaan."

**Afsluiter:**
> "Samengevat: we toonden de volledige keten — dreiging, aanval, detectie en preventie — gekoppeld aan een echte ransomwaregroep. Bedankt."

---

## Na de opname

- [ ] Bekijk de opname terug: audio verstaanbaar? Geen gevoelige tabs/notificaties in beeld?
- [ ] Exporteer als MP4 (H.264, 1080p).
- [ ] Upload naar een **downloadbare** locatie (OneDrive/SharePoint van de PXL-account, deel-link op "iedereen met de link — kan downloaden").
- [ ] Plak de link in `docs/rapport/eindrapport.md` (veld *Video-opname demo*) én in de presentatie.

> Snel aanvalsstukje reproduceren zonder browser? Zie `red-team/scripts/08_demo_reproductie.sh`.
