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
