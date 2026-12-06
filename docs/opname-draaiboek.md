# Opname-draaiboek — HealthBridge demo-video

Stap-voor-stap script voor de **video-opname** van de presentatie/demo (vereist als
downloadbare link bij de inlevering). Richtduur: **8–12 minuten**. Neem op met OBS Studio
of de ingebouwde schermopname; spreek rustig in en toon telkens wat je doet.

> Zorg dat de app draait vóór de opname: `cd app && docker compose up -d` (poort 8080).

---

## Voorbereiding (vóór de opname)

- [ ] App draait op http://localhost:8080 (of de Azure-URL)
- [ ] `pip install -r red-team/tools/requirements.txt`
- [ ] Twee browservensters: één normaal (aanvaller), één **incognito** (slachtoffer)
- [ ] Terminal open in `red-team/tools/`
- [ ] OWASP ZAP-rapport open (reflected XSS zichtbaar)
- [ ] GitHub Actions-run (rood) open; Sentinel Logs open (optioneel)
- [ ] Schermopname getest (beeld + geluid)

---

## Scène 1 — Intro & context (1 min)
- Toon de **publieke website** (home → over ons → team → contact).
- "HealthBridge is een fictief Belgisch zorgportaal in Azure. We tonen een volledige
  aanvalsketen én de verdediging ertegen. Ons scenario PHANTOM-MED is gebaseerd op de
  ALPHV/BlackCat-groep (Change Healthcare, 2024)."
- Log kort in als `admin` / `admin123`, toon het dashboard, log uit.

## Scène 2 — De scan (1 min)
- Toon het **ZAP-rapport**: *Cross Site Scripting (Reflected)* op `/login`.
- "DAST vond een reflected XSS op de loginpagina. Dat wordt ons toegangspunt. SQL
  Injection staat op PASS — die hebben we verholpen."

## Scène 3 — Session capture via XSS (2,5 min)
- Terminal: `python live_capture.py --url http://localhost:8080 --vector reflected`
- Kopieer de geprinte `/login?msg=...`-link naar het **incognitovenster**.
- Log daar in als `dr.peeters` / `Peeters!456`.
- Terug naar de terminal: toon **COOKIE OPGEVANGEN** en **SESSIE OVERGENOMEN**.
- "Op het moment van inloggen stuurt de payload de session-cookie naar ons — de cookie
  heeft geen HttpOnly. We zijn dr.peeters, zonder zijn wachtwoord. Dit is MITRE T1539."

## Scène 4 — Command injection → RCE → dump → crack (2,5 min)
- Terminal: `python cmd_exploit.py --url http://localhost:8080 --login admin:admin123 --crack wordlist.txt`
  _(of `--cookie <buitgemaakte_session>` uit scène 3)_
- Toon de gedumpte **users-tabel (MD5)** en daarna **7/7 gekraakt**.
- "De diagnosepagina plakt invoer in een shell — remote code execution. We dumpen de
  gebruikerstabel; de wachtwoorden zijn ongezouten MD5 en kraken in een fractie van een
  seconde. Gelijk aan hashcat -m 0."

## Scène 5 — (optioneel) Session forgery (30 sec)
- Terminal: `python session_demo.py --secret healthbridge2024 --user admin --url http://localhost:8080`
- "Met het hardcoded secret signeren we zelfs zónder diefstal een geldige admin-cookie."

## Scène 6 — Verdediging: pipeline & detectie (2 min)
- GitHub Actions: toon de **rode** security-pipeline (Gitleaks, Semgrep, Trivy, ZAP, Checkov).
- "Elke kwetsbaarheid wordt vóór deployment gevonden; de security gate blokkeert."
- Sentinel: toon KQL-regel **09 (web-app injection)** en een alert.
- IR-playbook: wijs de containment-stappen aan (sessies invalideren, secret roteren, patchen).

## Scène 7 — Remediatie & afsluiting (1 min)
- Toon het **remediatierapport** (voor/na pipeline-tabel).
- "Fixes: geen shell + allowlist, output-escaping + CSP, HttpOnly-cookies, secret in Key
  Vault, bcrypt met salt, least-privilege RBAC. Daarna gaat de pipeline groen."
- Sluit af met de kernboodschap: **diepteverdediging** — meerdere kleine fouten samen
  veroorzaken de breach; shift-left + detectie + respons breken de keten.

---

## Taakverdeling in de video
| Spreker | Scènes |
|---------|--------|
| Ilkay | 1–2 (context, scan, architectuur/CTI) |
| Burak | 3–5 (live aanvallen) |
| Ferre | 6–7 (pipeline, detectie, remediatie) |

> Tip: knip lange installs/wachttijden eruit in de montage; houd het tempo hoog.
