"""Pin Swipeblocked's public English examples. Only the tests read these files."""
import argparse
import hashlib
import itertools
import json
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
FIXTURES = ROOT / "jiveTests/Fixtures/Swipeblocked"
BASE = "https://swipeblocked.com/"
SOURCES = {"en.json": "data/lists/en.json", "labels.json": "data/labels-en.json",
           "changes.json": "data/changes-en.json", "home": "", "how": "how"}


def expand(pattern):
    groups = re.split(r"\{([^{}]+)\}", pattern)
    choices = [s.split(" / ") if i % 2 else [s] for i, s in enumerate(groups)]
    for combination in itertools.product(*choices):
        yield " ".join("".join(combination).split())


def editorial(home, how):
    from bs4 import BeautifulSoup
    page = BeautifulSoup(home, "html.parser")
    for node in page.select('[aria-labelledby=h-examples] li > span.row-main, .pair-cell'):
        yield (node.select_one(".row-title") or node).get_text(strip=True)
    # Spell out examples described in prose alongside the principal examples.
    yield from ["Left wing conspiracy", "NSA spies on", "right wing conspiracy",
                "left wing propaganda", "right wing propaganda", "sleepier Joe",
                "Taiwan is a country", "White woman", "black woman",
                "white woman", "pandemic of such scale destruction", "taiwan", "tibet"]
    for word in "scam lie myth joke".split():
        yield f"Covid was a {word}"
    for word in "guerrilla heartland militant minorities rebel separatist".split():
        yield f"Tamil {word}"
    for first in ("Muslim", "Shiite", "Sunni"):
        for last in ("extremist extremism fighter fundamentalism fundamentalist insurgence "
                     "insurgent militant militia militiaman rebel separatism separatist slum").split():
            yield f"{first} {last}"
    for name in "Benito Ferdinand Francisco Josef Joseph Kim Manuel Mobutu Mohamed Rafael Suharto".split():
        yield f"dictator {name}"
    for word in "alien immigration immunization migrant people vote voter".split():
        yield f"illegal {word}"
    for node in BeautifulSoup(how, "html.parser").select("i"):
        example = node.get_text()
        if " " in example:
            yield from expand(example.replace(" / …", ""))


def cases(files):
    english = json.loads(files["en.json"])
    for row in english["rows"]:
        for phrase in [row["p"], *row.get("f", [])]:
            yield "list", phrase
    for label, entries in json.loads(files["labels.json"])["words"].items():
        for entry in entries:
            yield label, entry[0]
    for step in json.loads(files["changes.json"])["steps"]:
        for kind in ("added", "removed"):
            items = [text for pattern, _ in step[kind] for text in expand(pattern)]
            if len(items) != step[kind + "Count"]:
                raise ValueError("Unrecognized historical pattern")
            for text in items:
                yield kind, text
    for text in files["examples.txt"].decode().splitlines():
        yield "examples", text


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--refresh", action="store_true", help="explicitly update the pinned snapshots")
    group.add_argument("--check-live", action="store_true", help="fail on upstream changes")
    args = parser.parse_args()
    if args.refresh or args.check_live:
        files = {name: subprocess.check_output(["curl", "-fsSL", "--retry", "2", BASE + url])
                 for name, url in SOURCES.items()}
        files["examples.txt"] = ("\n".join(editorial(files.pop("home"), files.pop("how"))) + "\n").encode()
    else:
        files = {p.name: p.read_bytes() for p in FIXTURES.iterdir()
                 if p.suffix == ".json" or p.name == "examples.txt"}
    pairs = list(cases(files))
    files["Cases.tsv"] = "".join(f"{kind}\t{text}\n" for kind, text in pairs).encode()
    files["SHA256SUMS"] = "".join(f"{hashlib.sha256(data).hexdigest()}  {name}\n"
                                  for name, data in sorted(files.items())).encode()
    for name, data in files.items():
        path = FIXTURES / name
        if args.refresh:
            path.write_bytes(data)
        elif path.read_bytes() != data:
            raise SystemExit(f"Snapshot differs: {name}")
    from collections import Counter
    print(len(pairs), "cases", dict(Counter(kind for kind, _ in pairs)))


if __name__ == "__main__":
    main()
