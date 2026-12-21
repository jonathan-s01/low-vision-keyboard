"""Turns a FUTO swipe .jsonl file into the tuning and held-out TSV files that the swipe tests read.

Run: python3 -I scripts/make_futo_tsv.py INPUT.jsonl TUNE.tsv HELD.tsv

Sessions are split whole (never one session in both files) and balanced by size, so the held-out
file measures swipes from people the tuning never saw. Columns:
session-tail, word, canvas width, canvas height, distance, path (x,y,milliseconds), sentence, word index in sentence.
"""
import json
import re
import sys

src, out_tune, out_held = sys.argv[1:4]
rows = []
with open(src, "rb") as f:
    for line in f.read().split(b"\n")[:-1]:
        r = json.loads(line)
        w = r["word"].lower()
        pts = r["data"]
        if len(pts) < 3 or not re.fullmatch(r"[a-z']+", w):
            continue
        rows.append((r["session"], w, r["canvas_width"], r["canvas_height"], r["distance"],
                     " ".join(f"{p['x']:.5f},{p['y']:.5f},{p['t'] - pts[0]['t']}" for p in pts),
                     r["sentence"].replace("\t", " "), r["word_idx"]))
sizes = {}
for r in rows:
    sizes[r[0]] = sizes.get(r[0], 0) + 1
part = {}
count = [0, 0]
for s in sorted(sizes, key=lambda s: -sizes[s]):
    k = 0 if count[0] <= count[1] else 1
    part[s] = k
    count[k] += sizes[s]
outs = [open(out_tune, "w"), open(out_held, "w")]
for r in rows:
    outs[part[r[0]]].write(f"{r[0][-8:]}\t{r[1]}\t{r[2]}\t{r[3]}\t{r[4]:.2f}\t{r[5]}\t{r[6]}\t{r[7]}\n")
print(len(rows), count)
