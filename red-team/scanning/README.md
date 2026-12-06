# Vulnerability scanning — OWASP ZAP runbook

Deze map documenteert de kwetsbaarheidsscan die de aanval start: we scannen de draaiende
HealthBridge-app met **OWASP ZAP** (DAST), vinden de **reflected XSS** op de loginpagina,
en gebruiken die bevinding vervolgens in `red-team/tools/live_capture.py`.

> Alleen voor de eigen, geautoriseerde HealthBridge-labomgeving.

---

## 0. Voorwaarde: app draait

```bash
cd app
docker compose up -d        # http://localhost:8080
```

---

## 1. ZAP baseline scan (snel, passief + spider)

```bash
docker run --rm -t \
  -v "$(pwd):/zap/wrk:rw" \
  ghcr.io/zaproxy/zaproxy:stable zap-baseline.py \
  -t http://host.docker.internal:8080 \
  -r zap-baseline-report.html
```

- `host.docker.internal` laat de ZAP-container de app op de host bereiken (Docker Desktop
  op Windows/macOS). Op Linux: `--network host` en `-t http://localhost:8080`.
- Het HTML-rapport verschijnt in de huidige map.

## 2. ZAP full scan (actief — vindt de reflected XSS)

```bash
docker run --rm -t \
  -v "$(pwd):/zap/wrk:rw" \
  ghcr.io/zaproxy/zaproxy:stable zap-full-scan.py \
  -t http://host.docker.internal:8080 \
  -r zap-full-report.html
```

> De full scan voert actieve aanvallen uit en duurt enkele minuten — dat is normaal.

---

## 3. Verwachte bevindingen

| Bevinding | ZAP-status | Betekenis |
|-----------|-----------|-----------|
| **Cross Site Scripting (Reflected)** | WARN/FAIL | `msg`-parameter op `/login` wordt ongeëscaped teruggegeven → **startpunt van de aanval** |
| Absence of Anti-CSRF Tokens | WARN | formulieren zonder CSRF-token |
| Missing Content-Security-Policy | WARN | geen CSP → XSS niet gemitigeerd |
| Cookie without HttpOnly flag | WARN | sessiecookie leesbaar via JS (CWE-1004) |
| **SQL Injection** | **PASS** | verholpen — geparametriseerde queries |

De stored XSS (`/notes`, `/announcement`) en de command injection (`/diagnostics`) zitten
achter authenticatie; voor die endpoints gebruik je een geauthenticeerde ZAP-scan
(context + sessiecookie) of de handmatige exploit-tools.

---

## 4. Van scan naar exploit

```bash
cd ../tools
pip install -r requirements.txt

# gebruik de reflected XSS-bevinding om een sessie te kapen
python live_capture.py --url http://localhost:8080 --vector reflected

# command injection op /diagnostics (handmatig in de browser), bv. `&& cat app.py`
# -> onthult het hardcoded secret -> forge een admin-sessie:
python session_demo.py --secret healthbridge2024 --user admin --url http://localhost:8080
```

---

## 5. Aanvullende tools (referentie)

- **Nikto** — `nikto -h http://localhost:8080` (snelle webserver-checks).
- **Nuclei** — `nuclei -u http://localhost:8080` (template-gebaseerde checks).
- **hashcat / john** — de app slaat wachtwoorden op als ongezouten MD5; die zijn offline te kraken (`-m 0` / `--format=raw-md5`). Gedocumenteerd als risico, niet in de demo uitgevoerd.
