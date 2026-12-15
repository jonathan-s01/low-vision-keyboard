"""Builds KeyboardCore's bigrams.bin from SymSpell's frequency_bigramdictionary_en_243_342.txt.

Run: python3 -I scripts/make_bigrams.py INPUT.txt [WORDS.txt] [OUTPUT.bin]

Only pairs where both words are in words.txt are kept, and words are stored as their line number
in words.txt, so rebuild this file whenever words.txt changes. The file starts with a checksum of
the word list, and the decoder ignores the bigrams if it doesn't match.

Each pair stores the log of P(next | previous), where the probability is the pair's count over
the total of all kept pairs that start with the same word, in steps of 1/16, as one byte.

File layout, all little-endian:
  "BGM1", word count u32, word list checksum u32, previous-word count u32, pair count u32,
  previous-word line numbers u16[], first-pair offsets u32[previous count + 1],
  next-word line numbers u16[] (ascending within each previous word), log probabilities u8[].
"""
import math
import struct
import sys

ROOT = "KeyboardCore/Sources/KeyboardCore/Resources/"
STEP = 16


def checksum(words: list[str]) -> int:
    """FNV-1a over the words, each followed by a newline."""
    h = 0x811C9DC5
    for word in words:
        for byte in (word + "\n").encode("utf-8"):
            h = ((h ^ byte) * 0x01000193) & 0xFFFFFFFF
    return h


def main() -> None:
    source = sys.argv[1]
    words_path = sys.argv[2] if len(sys.argv) > 2 else ROOT + "words.txt"
    output = sys.argv[3] if len(sys.argv) > 3 else ROOT + "bigrams.bin"
    with open(words_path, encoding="utf-8") as f:
        words = [line.split("\t")[0] for line in f if line.strip()]
    assert len(words) < 65536
    index: dict[str, int] = {}
    for i, word in enumerate(words):
        key = word.lower().replace("'", "")
        # Words come most frequent first, so the first one wins ("I'll" over "ill").
        index.setdefault(key, i)
        index.setdefault(word.lower(), i)
    pairs: dict[int, dict[int, int]] = {}
    with open(source, encoding="utf-8-sig") as f:
        for line in f:
            parts = line.split()
            if len(parts) != 3 or not parts[2].isdigit():
                continue
            a, b = index.get(parts[0]), index.get(parts[1])
            if a is None or b is None:
                continue
            row = pairs.setdefault(a, {})
            row[b] = row.get(b, 0) + int(parts[2])
    previous = sorted(pairs)
    offsets = [0]
    nexts: list[int] = []
    quantised: list[int] = []
    for a in previous:
        row = pairs[a]
        total = sum(row.values())
        for b in sorted(row):
            nexts.append(b)
            quantised.append(min(255, round(-math.log(row[b] / total) * STEP)))
        offsets.append(len(nexts))
    with open(output, "wb") as f:
        f.write(b"BGM1")
        f.write(struct.pack("<IIII", len(words), checksum(words), len(previous), len(nexts)))
        f.write(struct.pack(f"<{len(previous)}H", *previous))
        f.write(struct.pack(f"<{len(offsets)}I", *offsets))
        f.write(struct.pack(f"<{len(nexts)}H", *nexts))
        f.write(bytes(quantised))
    print(f"wrote {len(nexts)} pairs after {len(previous)} words to {output}")


if __name__ == "__main__":
    main()
