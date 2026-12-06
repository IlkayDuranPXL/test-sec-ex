# PHANTOM-MED — Python exploitation framework

**Les:** Python Hacking Tools (Scripting for Ethical Hacking) — Security Expert, PXL
**Doelwit:** de eigen kwetsbare HealthBridge-lab-app
**Taal:** Python 3.10+

Een zelfgeschreven offensieve tool die de volledige **PHANTOM-MED**-aanvalsketen
automatiseert tot één reproduceerbaar hulpmiddel, in plaats van losse handmatige
stappen. Dit demonstreert het cursusonderdeel *"Python gebruiken om tools en
scripts te ontwikkelen die security-testing, kwetsbaarheidsontdekking en ethical
hacking automatiseren in gecontroleerde omgevingen."*

> ⚠️ **Ethisch gebruik** — uitsluitend tegen de eigen HealthBridge-labomgeving
> waarvoor toestemming bestaat. Draai dit nooit tegen systemen die je niet mag testen.

---

## Installatie

```bash
cd red-team/tools
pip install -r requirements.txt
```

## Modules

| Module | Aanval | MITRE ATT&CK |
|--------|--------|--------------|
| `recon` | Bereikbaarheid + fingerprint (server, loginformulier) | T1595 |
| `bypass` | SQL injection login bypass (probeert meerdere payloads) | T1190 |
| `creds` | UNION-based extractie van credentials uit `users` | T1555 |
| `patients` | Boolean-based dump van alle patiëntrecords | T1005 |
| `forge` | Flask session forgery met het gelekte `secret_key` | T1078 / CWE-798 |
| `full` | Volledige keten + JSON-rapport | alle bovenstaande |

## Gebruik

```bash
# Volledige aanvalsketen tegen de lokale Docker-app, met rapport
python phantom_med.py --url http://localhost:8080 full --json report.json

# Enkel credentials extraheren (verbose)
python phantom_med.py --url http://localhost:8080 creds -v

# Session forgery als een specifieke gebruiker
python phantom_med.py --url http://localhost:8080 forge --forge-user dr.peeters

# Tegen de Azure-deployment
python phantom_med.py --url https://healthbridge-lab-app.azurewebsites.net full
```

## Voorbeeldoutput (ingekort)

```
[bypass]  SQL injection login bypass (T1190)
  payload "' OR '1'='1' --"  -> GESLAAGD
  [+] authenticatie omzeild zonder geldig wachtwoord
[creds]   UNION-based credential-extractie (T1555)
  admin         : admin123
  dr.peeters    : Peeters!456
  [+] 7 credentials geëxtraheerd
[forge]   Flask session forgery als 'admin' (CWE-798)
  [+] geforgede sessie aanvaard — ingelogd als admin zonder wachtwoord
[summary] 7 credentials · 24 patiënten · 4 MITRE-technieken
```

## Technische opzet (voor de verdediging)

- **`requests.Session`** houdt cookies vast over de keten heen (bypass → dump).
- **Payload-rotatie**: de bypass-module probeert meerdere SQLi-payloads en stopt
  bij de eerste die naar `/dashboard` leidt.
- **HTML-parsing** zonder externe dependency: regex op `<td>`-cellen, geneste
  tags (zoals de `<a>`-link in de patiënt-ID) worden gestript.
- **Session forgery** gebruikt de *echte* Flask-signeringsroutine
  (`SecureCookieSessionInterface`) i.p.v. een herimplementatie — identiek aan wat
  `flask-unsign` doet — en **verifieert** de geforgede cookie door er `/dashboard`
  mee op te vragen.
- **Gestructureerd rapport** via een `@dataclass` → JSON, met MITRE-TTP's per stap.
- **Exit codes**: `0` ok, `2` doelwit onbereikbaar, `130` onderbroken.

## Koppeling met het blue team

De JSON-output (credentials, patiënt-IDs, gebruikte payloads) is bedoeld als
*purple team*-input: de bevindingen voeden de Sentinel KQL-detectieregels
(`blue-team/sentinel/kql-rules/09_sql_injection_attempt.kql`) en het
remediatierapport. Zo sluit de offensieve tool de cirkel met detectie en fix.
