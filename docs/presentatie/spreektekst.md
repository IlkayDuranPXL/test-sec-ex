# Spreektekst — HealthBridge / PHANTOM-MED

**Opzet:** 3 sprekers × ±4 min = 12 min + **demo 5 min** ≈ **17 min** (daarna vragenronde).
Lees niet woord-voor-woord op; gebruik dit als leidraad. Slidenummers verwijzen naar
`HealthBridge-PHANTOM-MED.pptx`.

| Spreker | Slides | Tijd |
|---------|--------|------|
| **Spreker 1 — Ilkay** | 1 – 8 (context, CTI, aanpak, architectuur) | ±4 min |
| **Spreker 2 — Burak** | 9 – 14 (red team) + **live demo** | ±4 min + **5 min demo** |
| **Spreker 3 — Ferre** | 15 – 24 (blue team, DevSecOps, resultaten) | ±4 min |

---

## 🎙️ Spreker 1 — Ilkay (±4 minuten)

### Slide 1 — Cover
"Goeiemiddag iedereen. Wij zijn Ilkay, Burak en Ferre, en wij stellen ons project voor
het vak Security Expert voor: **PHANTOM-MED**. Het is een geïntegreerde security-case rond
een zorgportaal in Azure, waarin we een volledige aanvalsketen tonen én de verdediging
ertegen. Ik begin met de context, Burak doet straks de aanval met een live demo, en Ferre
sluit af met de verdediging."

### Slide 2 — Agenda
"Kort de rode draad: eerst het scenario en het dreigingsbeeld, dan onze aanpak en
architectuur, vervolgens het red team met de demo, daarna het blue team — detectie en
respons — en we eindigen met de DevSecOps-pijplijn, de resultaten en onze lessons learned."

### Slide 3 — Context (sectie)
"Laten we beginnen bij het scenario."

### Slide 4 — Scenario
"HealthBridge is een fictief Belgisch ziekenhuis met een online patiëntenportaal in Azure.
Daarin zitten patiëntdossiers, diagnoses en afspraken — bijzondere persoonsgegevens onder
artikel 9 van de GDPR. De beschikbaarheid van dat systeem raakt rechtstreeks de
patiëntveiligheid, dus de inzet is hoog. Onze aanvaller noemen we PHANTOM-MED, en die is
niet verzonnen: we baseerden hem op **ALPHV/BlackCat**, de groep achter de Change
Healthcare-aanval van begin 2024 — de grootste healthcare-breach ooit, met zo'n 6 terabyte
gestolen data."

### Slide 5 — CTI
"Dat brengt ons bij Cyber Threat Intelligence. We hebben de technieken van ALPHV — hun
TTP's — vertaald naar een concreet, reproduceerbaar aanvalspad in ons eigen lab. Je ziet
hier de koppeling: sessiediefstal wordt bij ons cross-site scripting, hun execution op de
host wordt onze command injection, het misbruik van geldige accounts wordt session forgery,
en de cloud credential access modelleren we via de Managed Identity. Elke stap is gemapt op
een MITRE ATT&CK-techniek."

### Slide 6 — Aanpak (sectie)
"Dan onze aanpak en architectuur."

### Slide 7 — Architectuur
"De volledige infrastructuur staat als Infrastructure-as-Code in Bicep — dus
reproduceerbaar met één commando. Bovenaan zie je de flow: de gebruiker, of de aanvaller,
praat via HTTPS met een App Service die onze Flask-applicatie draait als Docker-container
uit de Azure Container Registry. Die app haalt via een Managed Identity de
database-verbinding uit Key Vault en praat met een private Azure SQL. En rechts, cruciaal
voor het blue team: Log Analytics en Microsoft Sentinel, met tien detectieregels."

### Slide 8 — Methodologie
"Onze methodologie combineert drie invalshoeken. Het **red team** bouwt bewust kwetsbaar en
valt aan. Het **blue team** detecteert, reageert en herstelt. En de **DevSecOps-pijplijn**
vangt alles al vóór productie af. Als rode draad door alles heen gebruiken we erkende
frameworks: MITRE ATT&CK, NIST voor incident response, ISO 27001, de OWASP Top 10 en STRIDE
voor het threat model. Burak neemt het nu over met de aanval zelf."

---

## 🎙️ Spreker 2 — Burak (±4 minuten + 5 min demo)

### Slide 9 — Red team (sectie)
"Bedankt Ilkay. Ik laat zien hoe één gestolen sessie uitgroeit tot een volledige
accountovername."

### Slide 10 — Kwetsbaarheden
"We hebben vijf kwetsbaarheden ingebouwd — en dat is bewust, want de les is juist dat elke
fout op zich klein lijkt. We hebben cross-site scripting, een sessie-cookie zonder de
HttpOnly-vlag, command injection op een diagnosepagina, een hardcoded session-secret, en
wachtwoorden die als ongezouten MD5 zijn opgeslagen. Allemaal gekoppeld aan de OWASP Top 10
en een CWE-nummer. Apart zijn ze misschien te overleven — samen vormen ze een complete
aanvalsketen."

### Slide 11 — Kill-chain
"Dit is die keten. Stap één: een reflected XSS op de loginpagina, die onze scan vond. Stap
twee en drie: daarmee stelen we de sessie-cookie van een zorgverlener en nemen we zijn
sessie over — zonder wachtwoord. Stap vier: via een command injection krijgen we remote
code execution op de server. Stap vijf: zo lezen we de broncode en vinden we het hardcoded
secret. En stap zes, de finale: met dat secret vervalsen we zelf een admin-sessie. De
kernboodschap: geen enkele stap vereist een wachtwoord."

### Slide 12–14 — "Ik laat dit nu live zien." → **start de demo (5 minuten)**

> **DEMO — 5 minuten.** Toon de vooraf opgenomen opname (geluid uit) en vertel er live bij,
> óf voer het live uit. Narratie:

**[0:00–1:30] Scan + session capture (slide 12)**
"Eerst de scan. OWASP ZAP meldt een reflected XSS op de loginpagina en een cookie zonder
HttpOnly — dat is ons toegangspunt. Nu start ik `live_capture.py`. Dat bouwt een
geprepareerde login-link met onze payload en wacht. Hier speel ik het slachtoffer: ik open
de link in een incognitovenster en log in als dr.peeters. Kijk naar de terminal:
**cookie opgevangen, sessie overgenomen** — we zijn nu dr.peeters, zonder zijn wachtwoord
ooit gezien te hebben. Dit is MITRE T1539."

**[1:30–3:00] Command injection → secret (slide 13)**
"Met die sessie ga ik naar de pagina Systeemdiagnose. Dit veld hoort een hostnaam te
controleren, maar de invoer wordt rechtstreeks in een shell-commando geplakt. Ik typ
`&& ls` — en ik krijg alle bestanden op de server te zien. Dat is remote code execution. Nu
`&& cat app.py` — en daar, in de broncode, staat het: `secret_key is healthbridge2024`. Een
hardcoded secret."

**[3:00–4:30] Session forgery — de finale (slide 14)**
"En dat secret is de hoofdsleutel. Flask-sessies zijn namelijk gewoon ondertekende cookies.
Met `session_demo.py` onderteken ik zelf een cookie met de inhoud 'user is admin'. Ik plak
die cookie in de browser, ik ververs — en ik ben ingelogd als **admin**. Geen wachtwoord,
geen gestolen sessie meer nodig, puur dat ene gelekte secret. Dit is OWASP A02 en MITRE
T1078: volledige accountovername."

**[4:30–5:00] Afronding**
"Hier stoppen we de aanval bewust; de maximale impact is aangetoond. Via diezelfde RCE
zouden we ook alle MD5-wachtwoorden kunnen dumpen en naar de cloud pivoten — dat hebben we
uitgewerkt in ons CTI- en remediatie-rapport. Ferre laat nu zien hoe we dit allemaal
detecteren en stoppen."

---

## 🎙️ Spreker 3 — Ferre (±4 minuten)

### Slide 15 — Blue team (sectie)
"Dank je Burak. Een aanval tonen is één ding — hem detecteren en stoppen is waar het echt
om draait. We volgen het NIST-raamwerk voor incident response."

### Slide 16 — Detect
"Eerst detectie. We draaien Microsoft Sentinel met tien KQL-regels, en belangrijk: élke
stap uit Buraks aanval heeft een detectie. De reflected XSS zien we in de HTTP-logs van de
App Service. Voor de command injection was er een uitdaging: die gaat via een POST-body, en
die staat niet in de HTTP-logs. Daarom laten we de applicatie zélf gestructureerde
security-events loggen — dat is een bewuste keuze. En onze trots is regel tien: die vangt de
session forgery, door te detecteren dat er een admin-actie gebeurt zónder dat er ooit een
succesvolle login was. Dat is precies het patroon van een vervalste sessie. Kortom: de
applicatie stuurt telemetrie naar de SIEM, en Sentinel correleert alles."

### Slide 17 — Respond & Recover
"Dan de respons. De snelste containment bij session forgery is het **secret roteren** —
daarmee worden in één klap álle vervalste én gestolen cookies ongeldig. Daarnaast sluiten
we de kwetsbare endpoints af en blokkeren we het aanvaller-IP; dat deel is geautomatiseerd
in een PowerShell-script, `containment.ps1`. Bij het herstel patchen we de command injection
met een allowlist, halen we het secret uit Key Vault, vervangen we MD5 door bcrypt met salt,
en beperken we de Managed Identity. En omdat het om patiëntdata gaat: een GDPR-melding
binnen 72 uur."

### Slide 18 — DevSecOps
"Maar het allerliefst stoppen we een kwetsbaarheid nog vóór ze live gaat. Onze
GitHub-pijplijn draait vijf security-gates: Gitleaks vindt het hardcoded secret, Semgrep de
command injection en de XSS, Trivy scant de dependencies, ZAP bevestigt de XSS en Checkov de
cloud-misconfiguraties. Faalt één gate, dan wordt er niet gedeployed. Elke kwetsbaarheid is
dus aantoonbaar vindbaar."

### Slide 19 — Remediatie
"Hier zie je het per kwetsbaarheid, voor en na. Links de onveilige code, rechts de fix. De
kern: geen shell-aanroepen met gebruikersinvoer, secrets in Key Vault, HttpOnly plus een
Content-Security-Policy, bcrypt in plaats van MD5, en least-privilege rechten."

### Slide 20–21 — Resultaten
"Even de resultaten. Zes stappen in de kill-chain, vijf pijplijn-gates, tien
Sentinel-regels, en honderd procent Infrastructure-as-Code. De volledige keten is end-to-end
getest, zowel lokaal als live op Azure. En belangrijk: elke kwetsbaarheid wordt gevonden in
de pijplijn, gedetecteerd in Sentinel én verholpen in ons remediatie-rapport."

### Slide 22 — Lessons learned
"Onze belangrijkste lessen: één coherente aanvalsketen zegt veel meer dan losse trucjes.
Secrets horen nooit hardcoded, maar in Key Vault met rotatie. Defense-in-depth is essentieel
— één fout mag nooit fataal zijn. En: security logging vanaf dag één, want je kunt alleen
detecteren wat je logt."

### Slide 23 — Securityconcepten
"Tot slot de rode draad: we hebben CTI en threat modeling toegepast, Security Operations met
Sentinel en app-telemetrie, AppSec via de OWASP Top 10 in de pijplijn, en dat allemaal
gekoppeld aan de frameworks MITRE, NIST, ISO 27001 en de GDPR."

### Slide 24 — Close
"Samengevat: diepteverdediging wint het van één grote muur. Onze repository en de demo-video
staan op het scherm. Bedankt voor jullie aandacht — we beantwoorden graag jullie vragen."

---

## ⏱️ Tips

- **Timing:** oefen met een timer. 4 min ≈ 550 woorden; dit script zit daar rond.
- **Demo:** geluid van de opname uit, jij praat erbovenop (zie checklist-eis).
- **Vragenronde:** verdeel vooraf wie welk type vraag pakt (Ilkay = CTI/scenario,
  Burak = aanval/exploitatie, Ferre = detectie/verdediging/cloud).
- **Overgangen:** sluit elke spreker af met één zin die de volgende introduceert (staat al
  in de tekst).
