"""Build an offline ranked English vocabulary. Phrases and content labels stay in tests."""
from importlib.metadata import distribution
from pathlib import Path
import re
from wordfreq import iter_wordlist

ROOT = Path(__file__).resolve().parents[1]
resources = ROOT / "jive/Resources"
source = distribution("wordfreq")
notes = source.metadata.get_payload()
license_text = notes[notes.index("## License"):notes.index("## Citing wordfreq")]
citations = notes[notes.index("## Citations to work")]
credits = f"""Jive English vocabulary · Dumpling Technologies
Adapted from Robyn Speer's wordfreq {source.version} (https://github.com/rspeer/wordfreq).
English frequency order, spelling selection and supplemental spellings.
This vocabulary is distributed under CC BY-SA 4.0.
https://creativecommons.org/licenses/by-sa/4.0/
Supplemental vocabulary from Derik Kauffman's Swipeblocked (https://swipeblocked.com/).
{(resources / "Swipeblocked-LICENSE.txt").read_text()}
{license_text}
{citations}"""
ordered = {}
for word in iter_wordlist("en"):
    if re.fullmatch("[a-z]+(?:'[a-z]+)*", word) and len(word) <= 24:
        if word == "i" or word.startswith("i'"):
            word = "I" + word[1:]
        ordered[word] = None
    if len(ordered) == 90000:
        break
supplement = set()
for case in (ROOT / "jiveTests/Fixtures/Swipeblocked/Cases.tsv").read_text().splitlines():
    supplement.update(case.split("\t")[1].split())
for word in sorted(supplement):
    ordered[word] = None
(resources / "English.lexicon").write_text(credits.rstrip() + "\n%%\n" + "\n".join(ordered) + "\n")
print(len(ordered), "English entries")
