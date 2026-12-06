"""
CeWL-equivalent: crawlt de doelsite en genereert een wordlist
met woorden + cijfercombinaties (zoals CeWL --with-numbers doet).
"""
import re
import requests
from bs4 import BeautifulSoup
from itertools import product

TARGET = "https://healthbridge-lab-app.azurewebsites.net"
YEARS = ["2023", "2024", "2025", "!"]
MIN_WORD_LENGTH = 5

def crawl(url):
    words = set()
    try:
        resp = requests.get(url, timeout=10, verify=False)
        soup = BeautifulSoup(resp.text, "html.parser")
        for tag in soup.find_all(string=True):
            for word in re.findall(r"[a-zA-Z]{%d,}" % MIN_WORD_LENGTH, tag):
                words.add(word.lower())
    except Exception as e:
        print(f"[!] Fout: {e}")
    return words

print(f"[*] Crawlen van {TARGET}...")
words = crawl(TARGET)
print(f"[*] {len(words)} woorden gevonden")

# Genereer variaties: woord + jaar
wordlist = list(words)
for word, suffix in product(words, YEARS):
    wordlist.append(f"{word}{suffix}")

# Schrijf naar bestand
output = "cewl_wordlist.txt"
with open(output, "w") as f:
    f.write("\n".join(wordlist))

print(f"[+] {len(wordlist)} entries geschreven naar {output}")
print(f"[*] Voorbeeld entries:")
for w in wordlist[:5]:
    print(f"    {w}")
