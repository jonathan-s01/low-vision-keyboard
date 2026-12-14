"""Builds KeyboardCore's words.txt from SymSpell's frequency_dictionary_en_82_765.txt.

Run: python3 -I scripts/make_wordlist.py INPUT.txt [OUTPUT.txt]

Words from scripts/extra_words.txt are added too. They fill gaps in the source, like "lol" and "iPhone".

Output lines are "word<TAB>weight", most frequent first. The weight is the natural log
of the count times 10, rounded, so the file is small and the decoder needs no big numbers.
"""
import math
import re
import sys
from pathlib import Path

KEEP = 50_000
DEFAULT_OUTPUT = "KeyboardCore/Sources/KeyboardCore/Resources/words.txt"

# The only one and two letter words kept. The source has many junk entries like "cd" and "la".
SHORT_WORDS = set(
    "a i of to in is on by it or be at as an we us if my do no he up so me go am hi oh ok ox ah ha yo id".split()
)
# Words with no vowel that are still fine.
NO_VOWEL_OK = {"hmm", "shh", "brr", "pst", "nth", "cwm", "tsk", "psst", "mrs", "mr", "dr"}
# The source writes some contractions without the apostrophe. The real forms are added below.
DROP = set(
    "dont cant wont im ive isnt arent wasnt werent didnt doesnt hasnt havent hadnt "
    "couldnt wouldnt shouldnt youre theyre thats whats lets hes shes theres wouldve couldve "
    "shouldve mustnt neednt aint youll youve theyll theyve weve whos heres wheres hows".split()
)
# Counts on the same scale as the source. Chosen by feel from everyday speech and writing.
CONTRACTIONS = {
    "I": 3_000_000_000, "I'm": 1_000_000_000, "I'll": 350_000_000, "I've": 350_000_000,
    "I'd": 150_000_000, "don't": 1_200_000_000, "it's": 1_800_000_000, "that's": 600_000_000,
    "can't": 600_000_000, "you're": 400_000_000, "we'll": 150_000_000, "didn't": 600_000_000,
    "doesn't": 350_000_000, "isn't": 300_000_000, "wasn't": 300_000_000, "won't": 250_000_000,
    "couldn't": 200_000_000, "wouldn't": 220_000_000, "shouldn't": 60_000_000,
    "aren't": 150_000_000, "weren't": 80_000_000, "haven't": 150_000_000, "hasn't": 100_000_000,
    "hadn't": 80_000_000, "let's": 200_000_000, "there's": 250_000_000, "what's": 200_000_000,
    "he's": 300_000_000, "she's": 250_000_000, "they're": 300_000_000, "we're": 300_000_000,
    "they'll": 80_000_000, "you'll": 120_000_000, "you've": 150_000_000, "we've": 100_000_000,
    "they've": 70_000_000, "he'll": 50_000_000, "she'll": 40_000_000, "who's": 60_000_000,
    "here's": 60_000_000, "where's": 30_000_000, "how's": 20_000_000, "that'll": 10_000_000,
    "y'all": 10_000_000, "ain't": 60_000_000, "o'clock": 30_000_000, "you'd": 60_000_000,
    "he'd": 40_000_000, "she'd": 30_000_000, "we'd": 40_000_000, "they'd": 30_000_000,
    "it'll": 70_000_000, "mustn't": 5_000_000, "needn't": 2_000_000, "would've": 30_000_000,
    "could've": 25_000_000, "should've": 25_000_000, "what'll": 3_000_000, "who'd": 5_000_000,
}


def keep(word: str) -> bool:
    if not re.fullmatch(r"[a-z]+", word) or word in DROP:
        return False
    if len(word) <= 2:
        return word in SHORT_WORDS
    if re.search(r"(.)\1\1", word):
        return False
    if not re.search(r"[aeiouy]", word) and word not in NO_VOWEL_OK:
        return False
    return True


def main() -> None:
    source = sys.argv[1]
    output = sys.argv[2] if len(sys.argv) > 2 else DEFAULT_OUTPUT
    counts: dict[str, int] = {}
    with open(source, encoding="utf-8-sig") as f:
        for line in f:
            parts = line.split()
            if len(parts) != 2 or not parts[1].isdigit():
                continue
            word = parts[0]
            if word == "i":
                continue
            if keep(word):
                counts[word] = max(counts.get(word, 0), int(parts[1]))
    for word, count in CONTRACTIONS.items():
        counts[word] = count
    # Extras may have capitals. They replace a lowercase copy of the same word.
    extras = Path(__file__).with_name("extra_words.txt")
    for line in extras.read_text(encoding="utf-8").splitlines():
        parts = line.split()
        if len(parts) != 2 or line.startswith("#") or not parts[1].isdigit():
            continue
        counts.pop(parts[0].lower(), None)
        counts[parts[0]] = int(parts[1])
    # "ill" and "id" stay real words, but rank below "I'll" and "I'd".
    for word, limit in (("ill", "I'll"), ("id", "I'd")):
        if word in counts:
            counts[word] = min(counts[word], counts[limit] - 1)
    ranked = sorted(counts.items(), key=lambda item: (-item[1], item[0]))[:KEEP]
    with open(output, "w", encoding="utf-8", newline="\n") as f:
        for word, count in ranked:
            f.write(f"{word}\t{round(math.log(count) * 10)}\n")
    print(f"wrote {len(ranked)} words to {output}")


if __name__ == "__main__":
    main()
