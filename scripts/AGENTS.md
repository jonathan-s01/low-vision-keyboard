# scripts

Python that rebuilds the data files in `KeyboardCore/Sources/KeyboardCore/Resources/`. Run each with `python3 -I`; the usage line is in each script's docstring. Check licences in `THIRD_PARTY.md` before adding a source.

- Rebuild order for words: `make_wordlist.py`, then `fix_web_counts.py`.
- Rebuild `bigrams.bin` (`make_bigrams.py`) whenever `words.txt` changes. It stores line numbers from `words.txt` plus a checksum, and the decoder ignores the pairs if the checksum doesn't match.
- `make_blocklist.py` keeps only blocked words that are also in `words.txt`, so rerun it after the word list changes.
