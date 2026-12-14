# Third-party material

## Word list (KeyboardCore/Sources/KeyboardCore/Resources/words.txt)

Built by `scripts/make_wordlist.py` from `frequency_dictionary_en_82_765.txt` in
[SymSpell](https://github.com/wolfgarbe/SymSpell) by Wolf Garbe, MIT licence, Copyright (c) 2018 Wolf Garbe.
Licence text: https://github.com/wolfgarbe/SymSpell/blob/master/LICENSE

SymSpell says the data comes from:

- Google Books Ngrams, licensed CC BY 3.0 (https://creativecommons.org/licenses/by/3.0/). Credit: Google.
- SCOWL, Spell Checker Oriented Word Lists, by Kevin Atkinson (http://wordlist.aspell.net/), used under its own permissive licence.

The script keeps lowercase a-z words, removes some junk entries, adds common contractions with
counts chosen by hand, keeps the 50,000 most frequent and stores the log of each count. Profanity
is not removed. Because the source is web text, it has some odd entries, like "jan" and "dec".

## Swipe decoder approach

`TemplateSwipeDecoder` is written for this project. It follows the template-matching method of
SHARK2 (Kristensson and Zhai, 2004) and takes its starting parameters from FlorisBoard's glide
typing (https://github.com/florisboard/florisboard, Apache-2.0), then retuned. It was tuned and
measured with recordings from https://huggingface.co/datasets/futo-org/swipe.futo.org (MIT,
Copyright 2025 FUTO), which are not included here. No FlorisBoard code is copied.

## Emoji list (KeyboardCore/Sources/KeyboardCore/Resources/emoji.txt)

Built by `scripts/make_emoji.py` from Unicode's
[emoji-test.txt](https://unicode.org/Public/emoji/latest/emoji-test.txt), version 18.0.
Copyright 1991-2026 Unicode, Inc., under the Unicode License V3. Full text: `licenses/Unicode.txt`.
