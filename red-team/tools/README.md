# Red team tools — HealthBridge

Python offensive tooling voor de PHANTOM-MED aanvalsketen op de app-laag.
**Alleen voor de eigen, geautoriseerde HealthBridge-labomgeving.**

```bash
pip install -r requirements.txt
```

| Script | Doel | Kwetsbaarheid | MITRE |
|--------|------|---------------|-------|
| `live_capture.py` | Wacht op een echte login en vangt de session-cookie via XSS; neemt de sessie over | Reflected/stored XSS + cookie zonder HttpOnly | T1539, T1550.004 |
| `cookie_catcher.py` | Standalone cookie-catcher (aanvallersserver) voor een handmatige live-demo | — | T1539 |
| `mitm_demo.py` | Geautomatiseerde end-to-end XSS-session-capture demo (deterministisch, geen browser nodig) | Stored XSS | T1539 |
| `cmd_exploit.py` | Command injection → dump users-tabel → (optioneel) hashes kraken | Command injection (RCE) | T1190, T1059, T1555 |
| `hash_cracker.py` | Offline MD5 dictionary-cracker (gelijk aan `hashcat -m 0`) | Zwakke wachtwoord-hashing | T1110.002 |
| `session_demo.py` | Flask session forgery met het hardcoded secret | Hardcoded secret (CWE-798) | — |

Uitgebreide uitleg en de volledige keten: **[`MITM_DEMO.md`](MITM_DEMO.md)**.

## Snelstart — volledige keten

```bash
# 1. Session capture via reflected XSS (wacht op login)
python live_capture.py --url http://localhost:8080 --vector reflected

# 2. Command injection -> dump -> crack (met geldige creds of de buitgemaakte cookie)
python cmd_exploit.py --url http://localhost:8080 --login admin:admin123 --crack wordlist.txt

# extra: session forgery via het hardcoded secret
python session_demo.py --secret healthbridge2024 --user admin --url http://localhost:8080
```

> De XSS-payloads exfiltreren **uitsluitend de session-cookie**, nooit wachtwoorden —
> een bewuste scope-beperking.
