"""Compare what XLSXOperationCheck could do with what it should.

    python -I compare_outcomes.py EDITED OUTCOMES [--write]

EDITED is the folder that XLSXOperationCheck wrote, with the file operations.tsv.
OUTCOMES is the file outcomes.tsv: a line for each operation that does not simply
work on a workbook of POI. It has the workbook, the operation, what happens, the
sheet and the reason. An operation that is refused in one place and works in the
next one has the lines of the refusals, and "OK" as the last one. So a library that
refuses more than it should, or less, makes this check fail. A sample of the
workbooks is compared with its own lines only. --write replaces the file.
"""

import sys
from collections import Counter
from pathlib import Path


def outcomes(text):
    """The lines by the workbook and the operation. The place of what works is left out."""
    found = {}
    for line in text.splitlines():
        if line and not line.startswith("#"):
            name, kind, status, sheet, reason = line.split("\t")
            found.setdefault((name, kind), []).append((status, sheet, "" if status == "OK" else reason))
    return found


def is_plain(lines):
    return len(lines) == 1 and lines[0][0] == "OK"


def main():
    edited, path = Path(sys.argv[1]), Path(sys.argv[2])
    found = outcomes((edited / "operations.tsv").read_text(encoding="utf-8"))
    kinds = sorted({kind for _, kind in found})
    names = {name for name, _ in found}
    if sys.argv[3:] == ["--write"]:
        lines = ["\t".join(("# workbook", "operation", "what happens", "sheet", "reason"))]
        for key in sorted(found):
            if not is_plain(found[key]):
                lines += ["\t".join((*key, *line)) for line in found[key]]
        path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    expected = {key: lines for key, lines in outcomes(path.read_text(encoding="utf-8")).items() if key[0] in names}
    wrong = 0
    for name in sorted(names):
        for kind in kinds:
            one = expected.get((name, kind))
            other = found.get((name, kind), [])
            if other != one if one else not is_plain(other):
                wrong += 1
                print(f"{name} {kind}: {other} instead of {one or 'OK'}"[:600])
    counts = Counter()
    for (_, kind), lines in found.items():
        word = lines[-1][0]
        counts[kind, "works in another place" if word == "OK" and len(lines) > 1 else word] += 1
    for kind in kinds:
        print(kind, {word: count for (each, word), count in sorted(counts.items()) if each == kind})
    print(f"{len(names)} workbooks, {wrong} outcomes that are not expected")
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main())
