"""Turn Unicode's emoji-test.txt into the keyboard's emoji list.

Usage: python3 -I scripts/make_emoji.py emoji-test.txt [OUTPUT]
Each output line: group, emoji version, emoji, name, skin tone versions separated by spaces.
"""
import re
import sys

TONES = range(0x1F3FB, 0x1F400)
OUTPUT = "KeyboardCore/Sources/KeyboardCore/Resources/emoji.txt"
LINE = re.compile(r"([0-9A-F ]+?)\s*; fully-qualified\s*# (\S+) E(\d+\.\d+) (.+)")


def plain(codes):
    """The emoji without skin tones or presentation marks, to match versions to their base."""
    return tuple(c for c in codes if c not in TONES and c != 0xFE0F)


group, base, rows = None, {}, []
for line in open(sys.argv[1], encoding="utf-8"):
    if line.startswith("# group: "):
        group = line[9:].strip()
    match = LINE.match(line)
    if not match or group == "Component":
        continue
    codes = [int(c, 16) for c in match[1].split()]
    tones = {c for c in codes if c in TONES}
    if not tones:
        row = [group, match[3], match[2], match[4].strip(), []]
        base[plain(codes)] = row
        rows.append(row)
    elif len(tones) == 1 and plain(codes) in base:
        # Pairs with two different tones are left out to keep the choices large and few.
        base[plain(codes)][4].append(match[2])

with open(sys.argv[2] if len(sys.argv) > 2 else OUTPUT, "w", encoding="utf-8") as out:
    for group, version, emoji, name, tones in rows:
        print(group, version, emoji, name, " ".join(tones), sep="\t", file=out)
print(f"{len(rows)} emoji, {sum(bool(r[4]) for r in rows)} with skin tones")
