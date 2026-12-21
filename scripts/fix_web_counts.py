"""Lowers the counts of web-page words in words.txt, so a swipe for "into" doesn't come out as "info".

Run once after make_wordlist.py: python3 -I scripts/fix_web_counts.py

The words come from scripts/web_words.txt. Their order in words.txt stays, so bigrams.bin still fits.
"""
from pathlib import Path

HERE = Path(__file__).resolve().parent
WORDS = HERE.parent / "KeyboardCore/Sources/KeyboardCore/Resources/words.txt"
lower: dict[str, int] = {}
for line in (HERE / "web_words.txt").read_text(encoding="utf-8").splitlines():
    if line and not line.startswith("#"):
        amount, *words = line.split()
        lower.update(dict.fromkeys(words, int(amount)))
rows = [line.split("\t") for line in WORDS.read_text(encoding="utf-8").splitlines()]
changed = 0
with open(WORDS, "w", encoding="utf-8", newline="\n") as f:
    for word, weight in rows:
        changed += word in lower
        f.write(f"{word}\t{int(weight) - lower.get(word, 0)}\n")
print(f"lowered {changed} of {len(lower)} words")
