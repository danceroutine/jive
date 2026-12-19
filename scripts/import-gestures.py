"""Recreate the small, independent human-input benchmark without keeping contributor metadata."""
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1] / "jiveTests/Fixtures"
COMMIT = "d71bf5fd7f45b3e7c2ed2d76a21b0dbd3b4ba566"
SOURCE = f"https://huggingface.co/datasets/futo-org/swipe.futo.org/resolve/{COMMIT}/"


def fetch(name, *flags):
    return subprocess.check_output(["curl", "-fsSL", "--retry", "2", *flags, SOURCE + name])


def main():
    # Bound the download even if the host stops accepting byte ranges.
    raw = fetch("test.jsonl", "--range", "0-11999999", "--max-filesize", "12582912")
    lines = raw.splitlines()[:1000]
    if len(lines) != 1000:
        raise ValueError("Missing test records")
    rows = []
    for line in lines:
        entry = json.loads(line)
        points = [f"{round(p['x']*1000)},{round(p['y']*1000)}" for p in entry['data']]
        rows.append("\t".join([entry["word"], *points]))
    (ROOT / "FUTO-LICENSE.txt").write_bytes(fetch("LICENSE"))
    (ROOT / "Gestures.tsv").write_text("\n".join(rows) + "\n")


if __name__ == "__main__":
    main()
