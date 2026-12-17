"""Builds KeyboardCore's blocked.txt: words that swipe typing and autocorrect never suggest.

Run: python3 -I scripts/make_blocklist.py LDNOOBW_EN.txt [WORDS.txt] [OUTPUT.txt]

LDNOOBW_EN.txt is the English file ("en") from the List of Dirty, Naughty, Obscene, and Otherwise
Bad Words, https://github.com/LDNOOBW/List-of-Dirty-Naughty-Obscene-and-Otherwise-Bad-Words,
CC BY 4.0. Only its words that are also in words.txt are kept, minus ALLOW, plus EXTRA.

Blocked words still type when spelled letter by letter, and autocorrect leaves them alone.
They are only never offered: not as a swipe result, an alternative, or a correction.
"""
import sys

DEFAULT_WORDS = "KeyboardCore/Sources/KeyboardCore/Resources/words.txt"
DEFAULT_OUTPUT = "KeyboardCore/Sources/KeyboardCore/Resources/blocked.txt"

# On the source list, but everyday, medical or news words that people need to write.
# The aim is to block swearing, slurs and crude slang, not topics.
ALLOW = set("""
anal anus bareback bestiality bondage clitoris cunnilingus domination dominatrix ejaculation
erotic escort eunuch fellatio fingering genitals grope hardcore hooker incest intercourse kinky
lolita lovemaking masturbate masturbating masturbation nipple nipples nude nudity orgasm orgy
panties panty pegging penis playboy poof pornography rape raping rapist rectum sadism scat
semen sex sexual sexuality sexually sexy skeet smut snatch sodomy suck sucks swastika swinger
threesome topless tushy undressing vagina viagra vibrator voyeur vulva zoophilia butt
""".split())

# Forms of blocked words, and a few others, that the source list leaves out.
EXTRA = set("""
arse bitching bitchy blowjobs boobies bugger buggers chink cocksucker cums cunts dicks douche
dyke dykes fags faggots fucked fucker fuckers fucks goddamn goddamned jackass motherfuckers
niggas niggaz niggers piss pissed pisses retard retarded retards shits shitting slutty sluts
twats wanker wanking whores wtf
""".split())


def main() -> None:
    source = sys.argv[1]
    words_path = sys.argv[2] if len(sys.argv) > 2 else DEFAULT_WORDS
    output = sys.argv[3] if len(sys.argv) > 3 else DEFAULT_OUTPUT
    with open(words_path, encoding="utf-8") as f:
        known = {line.split("\t")[0] for line in f if "\t" in line}
    with open(source, encoding="utf-8") as f:
        listed = {line.strip().lower() for line in f if line.strip()}
    missing = sorted(EXTRA - known)
    if missing:
        print("not in the word list, so not needed:", " ".join(missing))
    blocked = sorted(((listed & known) - ALLOW) | (EXTRA & known))
    with open(output, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(blocked) + "\n")
    print(f"wrote {len(blocked)} words to {output}")


if __name__ == "__main__":
    main()
