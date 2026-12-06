#!/usr/bin/env python3
"""
hash_cracker.py — Offline MD5 dictionary cracker (HealthBridge-lab)
==================================================================
De HealthBridge-database bewaart wachtwoorden als ONGEZOUTEN MD5-hash
(OWASP A02:2021 / CWE-916). Ongezouten, snelle hashes zijn triviaal te kraken
met een woordenlijst. Dit script demonstreert precies dat: voor elk woord in de
lijst wordt de MD5 berekend en vergeleken met de buitgemaakte hashes.

Gebruik:
  python hash_cracker.py users_dump.txt wordlist.txt

Invoerformaat users_dump.txt:  user:hash  (of één hash per regel)

Gelijkwaardig met standaardtools:
  hashcat -m 0 users_dump.txt wordlist.txt         # -m 0 = raw MD5
  john --format=raw-md5 --wordlist=wordlist.txt users_dump.txt

Alleen voor de eigen, geautoriseerde HealthBridge-labomgeving.
"""
import hashlib
import sys

C_G = "\033[92m"; C_Y = "\033[93m"; C_R = "\033[91m"; C_C = "\033[96m"; C_D = "\033[2m"; C_X = "\033[0m"


def load_targets(path):
    """Lees user:hash (of losse hash) regels in."""
    out = []
    with open(path, encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            if ":" in line:
                u, h = line.rsplit(":", 1)
            else:
                u, h = "?", line
            out.append((u, h.lower()))
    return out


def crack(targets, wordlist_path):
    """targets: lijst van (user, md5hex). Print en return gekraakte paren."""
    with open(wordlist_path, encoding="utf-8", errors="ignore") as f:
        words = [w.rstrip("\n") for w in f]
    rainbow = {hashlib.md5(w.encode()).hexdigest(): w for w in words}

    found = []
    for user, h in targets:
        pw = rainbow.get(h)
        if pw is not None:
            found.append((user, h, pw))
            print(f"    {C_G}[+]{C_X} {user:14} {C_D}{h}{C_X}  ->  {C_Y}{pw}{C_X}")
        else:
            print(f"    {C_R}[-]{C_X} {user:14} {C_D}{h}{C_X}  (niet in woordenlijst)")

    print(f"\n{C_C}[*]{C_X} {len(found)}/{len(targets)} hashes gekraakt "
          f"met {len(words)} woorden.")
    return found


def main():
    if len(sys.argv) != 3:
        print(__doc__)
        return 1
    targets = load_targets(sys.argv[1])
    print(f"\n{C_C}=== MD5 dictionary cracker — {len(targets)} hashes ==={C_X}\n")
    crack(targets, sys.argv[2])
    return 0


if __name__ == "__main__":
    sys.exit(main())
