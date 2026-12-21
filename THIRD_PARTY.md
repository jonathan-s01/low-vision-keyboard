# Third-party material

## Word list (KeyboardCore/Sources/KeyboardCore/Resources/words.txt)

Built by `scripts/make_wordlist.py` from `frequency_dictionary_en_82_765.txt` in
[SymSpell](https://github.com/wolfgarbe/SymSpell) by Wolf Garbe, MIT licence, Copyright (c) 2018 Wolf Garbe.
Licence text: https://github.com/wolfgarbe/SymSpell/blob/master/LICENSE

SymSpell says the data comes from:

- Google Books Ngrams, licensed CC BY 3.0 (https://creativecommons.org/licenses/by/3.0/). Credit: Google.
- SCOWL, Spell Checker Oriented Word Lists, by Kevin Atkinson (http://wordlist.aspell.net/), used under its own permissive licence.

The script keeps lowercase a-z words, removes some junk entries, adds common contractions with
counts chosen by hand, keeps the 50,000 most frequent and stores the log of each count. Swear
words stay in the list, so autocorrect leaves them alone when typed, but they are never suggested
(see the word filter below). Because the source is web text, it has some odd entries, like "jan" and "dec".
`scripts/fix_web_counts.py` then lowers the counts of words that web pages overuse.

## Word filter (KeyboardCore/Sources/KeyboardCore/Resources/blocked.txt)

Words that swipe typing and autocorrect never suggest. Built by `scripts/make_blocklist.py` from the
English list ("en") in [List of Dirty, Naughty, Obscene, and Otherwise Bad Words](https://github.com/LDNOOBW/List-of-Dirty-Naughty-Obscene-and-Otherwise-Bad-Words),
© 2012-2020 Shutterstock, Inc., licensed CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/,
full text in `licenses/CC-BY-4.0.txt`). Changed from the original: only words that are also in
words.txt are kept, everyday, medical and news words (such as "sex", "penis" and "rape") are taken
off, and other forms of the listed words (such as "fucked" and "shits") are added. The script lists both.

## Word pairs (KeyboardCore/Sources/KeyboardCore/Resources/bigrams.bin)

Built by `scripts/make_bigrams.py` from `frequency_bigramdictionary_en_243_342.txt` in the same
[SymSpell](https://github.com/wolfgarbe/SymSpell) repository, so the same MIT licence applies
(Copyright (c) 2018 Wolf Garbe, text in `licenses/SymSpell.txt`). SymSpell says its English data comes from
Google Books Ngrams (CC BY 3.0, credit: Google), as for the word list above.
The script keeps the pairs where both words are in words.txt (about 242,000 of them) and stores
each as word numbers and a one byte log probability, 0.8 MB in all. It must be rerun whenever words.txt changes.
The source has no apostrophes, so contractions have no pairs of their own.

## Swipe decoder approach

`TemplateSwipeDecoder` is written for this project. It follows the template-matching method of
SHARK2 (Kristensson and Zhai, 2004) and takes its starting parameters from FlorisBoard's glide
typing (https://github.com/florisboard/florisboard, Apache-2.0), then retuned. It was tuned and
measured with recordings from https://huggingface.co/datasets/futo-org/swipe.futo.org (MIT,
Copyright 2025 FUTO), which are not included here. `scripts/make_futo_tsv.py` turns them into the
files the tests read. No FlorisBoard code is copied.

## Emoji list (KeyboardCore/Sources/KeyboardCore/Resources/emoji.txt)

Built by `scripts/make_emoji.py` from Unicode's
[emoji-test.txt](https://unicode.org/Public/emoji/latest/emoji-test.txt), version 18.0.
Copyright 1991-2026 Unicode, Inc., under the Unicode License V3. Full text: `licenses/Unicode.txt`.
