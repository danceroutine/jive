"""Stage only the optional benchmark's model and left context in the runner's scratch directory."""
import hashlib
import json
from pathlib import Path
import runpy
import subprocess
import sys

REVISION = "0a9a44bbe4d5b8aa8d1ff579ffc40d4861ae2467"
SOURCE = f"https://huggingface.co/futo-org/futo-swipe/resolve/{REVISION}/chosen_planarian/"
FILES = {
    "context_lm.pte": "30aee96265c6f3831ea2536363796bc625b1fe4607e108edaadf936e82da3d3e",
    "vocab.txt": "a7db66376783b5a23ee3d4a2aaa8f2499fd9b35f975e92bcb248664c2cf6ebd1",
}


def main(directory):
    for name, checksum in FILES.items():
        data = subprocess.check_output(["curl", "-fsSL", "--retry", "2", SOURCE + name])
        if hashlib.sha256(data).hexdigest() != checksum:
            raise ValueError(f"Unexpected content for {name}")
        (directory / name).write_bytes(data)

    gestures = runpy.run_path(str(Path(__file__).with_name("import-gestures.py")))
    raw = gestures["fetch"]("test.jsonl", "--range", "0-11999999", "--max-filesize", "12582912")
    records = (gestures["ROOT"] / "Gestures.tsv").read_text().splitlines()
    with (directory / "preceding.tsv").open("w") as output:
        for line, record in zip(raw.splitlines()[:1000], records, strict=True):
            entry = json.loads(line)
            words = entry["sentence"].split()
            position = entry["word_idx"]
            if not 0 <= position < len(words) or words[position] != record.split("\t")[0]:
                raise ValueError("Mismatched benchmark context")
            print(" ".join(words[:position]), file=output)


if __name__ == "__main__":
    main(Path(sys.argv[1]))
