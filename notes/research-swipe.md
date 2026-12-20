# Research: swipe typing

Gathered 2026-12-14 by Sonnet subagents.

## Choice for the first release

Our own decoder, which compares the finger's path with the shape of each word. No ready-made Swift option was found. HeliBoard and CleverKeys use the GPL, which doesn't suit a closed App Store app. FUTO Keyboard's own code doesn't allow commercial use.

## Possible upgrade: FUTO Swipe

A small pretrained model, about 1 MB. [Model](https://huggingface.co/futo-org/futo-swipe), [paper](https://arxiv.org/html/2606.25247v1).

- The paper reports the right word first 92.5% of the time with a word list, on recorded phone swipes.
- On another set of real swipes, it scored 97.7% and a decoder like ours scored 91.2%.
- Commercial use appears to be allowed if the app shows a "powered by FUTO Swipe" notice. Read the full licence before shipping.
- Only ExecuTorch files are offered. Nobody has shown them running in an iPhone keyboard, or with very tall keys.
- The licence of FUTO's decoding library couldn't be read, so we would write that part ourselves.

Next step: measure our decoder on real swipes first, then compare the model on the same swipes.

## Previous word (bigrams), measured 2026-12-14

Apple's keyboard uses the words before the swiped one. We tried the one before, with SymSpell's
bigram list (MIT, from Google Books Ngrams, 242,000 pairs after keeping only words in words.txt, 0.8 MB).
A word's bonus is `weight * ln(1 - mix + mix * P(word | previous) / P(word))`, so a pair the data has seen
gains, an unseen one loses a little, and with no previous word nothing changes. Weight 0.35 and mix 0.5 were
picked on the tuning split only (the grid was flat from weight 0.35 to 0.7).

Real FUTO swipes, using the previous word of each swipe's own sentence (about 90% of swipes have one):

| | tuning top 1 / top 3 | held out top 1 / top 3 |
|---|---|---|
| no previous word | 0.870 / 0.942 | 0.797 / 0.876 |
| with previous word | 0.889 / 0.950 | 0.819 / 0.886 |

The synthetic benchmark does not use a previous word, so it is unchanged. Decoding time did not change
measurably (about 2 ms a swipe on a Mac). The table adds roughly 1.5 MB to the decoder in memory.
The dataset's sentences come from Wikipedia and are full of names, so a keyboard used for chat may gain more,
or less. A weaker point is that the pairs have no sentence starts and no contractions.

Key width given to the decoder. The dataset's keys touch, so pitch and drawn width are the same and the real
difference (gaps between keys) can't be measured on it. Scaling the width we pass by 0.88 / 1 / 1.12 / 1.25 gave
held-out top 1 of 0.810 / 0.819 / 0.826 / 0.834 (tuning 0.889 at 1, 0.896 at 1.12, 0.902 at 1.25, 0.903 at 1.5).
So the decoder wants a wider unit than the keys' own spacing, probably because fingers miss sideways more than
up and down. Passing the pitch (width plus gap) is therefore at least not worse. A separate horizontal scale
of about 1.25 is worth tuning on the phone and the synthetic set. It was not added.

## New scoring, measured 2026-12-19

Jonathan reported "into" coming out as "info". T is right above F, and the web word counts made the two
words almost equally common. Changes:

- All the clues in the score are weighted together by a fit (softmax) on real swipes, instead of by hand.
  Sideways and up-down distances have their own weights.
- Word counts weigh more than three times as much as before, next to the other clues.
- Web-page words ("info", "copyright", "jan", adult-site words) count for less. `scripts/web_words.txt` lists them, chosen by hand.
- Finger speed: fingers slow down at letters they mean.
- The first and last letter may be any of the 8 nearest keys, not 4.
- A swiped word that is deleted drops down the list for the next swipe (`SwipeRetry`).

Fitted on the tuning halves of swipe-2 (chat, reviews, TV) and swipe-3 (informal, rare words), up to 300 swipes a
person. Measured on other people, words in the list, right word first / in the first three:

| | before | after |
|---|---|---|
| swipe-2 held out | 0.839 / 0.917 | 0.884 / 0.948 |
| swipe-3 held out | 0.836 / 0.915 | 0.875 / 0.941 |
| swipe-4 held out (lookalike words, no sentences) | 0.672 / 0.863 | 0.733 / 0.908 |

Speed gave most of the lookalike gain (about 0.05). Invalid swipes (`distance` of 100000 or more) are left out, so these are not comparable
with the table above.

Tried and dropped: everyday word counts from Android's keyboard dictionary. They added about 0.01 on lookalikes
and almost nothing elsewhere, and its notice says the dictionaries belong to Lexiteria and are "used by permission",
which doesn't suit an MIT project. Counts worked out from our own word pairs (books) added nothing. A clue for the
worst miss along the path added nothing either. Correcting each person's average
landing error from their first 30 swipes changed nothing (0.879 to 0.878, 0.884 to 0.887, 0.773 to 0.771), as
most people land within 0.2 of a key. So the practice screen only turns a correction on if it fixes words.

Still unsolvable from the path alone: "of" and "off", "to" and "too", "for" and "four" draw the same line.
