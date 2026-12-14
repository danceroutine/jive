"""Extract code points and English short names for display with the system font."""
from pathlib import Path
import subprocess

output = Path(__file__).resolve().parents[1] / "jive/Resources"
source = "https://www.unicode.org/Public/17.0.0/emoji/emoji-test.txt"
lines = subprocess.check_output(["curl", "-fsSL", source]).decode().splitlines()
rows = []
for line in lines:
    if "; fully-qualified" in line:
        emoji, version, name = line.split("# ", 1)[1].strip().split(" ", 2)
        rows.append(f"{emoji}\t{name}")
if len(rows) != 3944:
    raise ValueError("Unexpected Unicode 17.0 fully qualified count")
notice = subprocess.check_output(["curl", "-fsSL", "https://www.unicode.org/license.txt"])
(output / "Unicode-LICENSE.txt").write_bytes(notice)
(output / "Emoji.tsv").write_text("\n".join(rows) + "\n")
