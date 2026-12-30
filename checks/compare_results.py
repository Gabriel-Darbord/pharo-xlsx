"""Compare the results of this library with those that Excel stored.

    python -I checks/compare_results.py RESULTS ORIGINALS KNOWN

RESULTS is the file that XLSXResultCheck wrote: a line for each result that is not the same, and the
count at the end. ORIGINALS is the folder of its workbooks. KNOWN is known-results.tsv, where the second result is `-`
when the library gives none. A difference that is not in the list makes the check fail, and so
does a line of the list that is no longer true.
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from known_results import Known  # noqa: E402


def main():
    known = Known(sys.argv[3])
    bad = 0
    lines = Path(sys.argv[1]).read_text(encoding="utf-8").splitlines()
    for line in lines[:-1]:
        workbook, cell, kind, stored, computed, *_ = line.split("\t")
        if kind == "failed" or not known.explains(workbook, cell, stored, "-" if kind == "none" else computed):
            bad += 1
            print(line)
    for line in known.outdated({path.name for path in Path(sys.argv[2]).iterdir()}):
        bad += 1
        print("No longer true:", line)
    if not lines or not lines[-1].startswith("# ") or lines[-1].startswith("# 0 "):
        bad += 1
        print("The check did not end, or compared nothing")
    print(f"{lines[-1][2:] if lines else ''}, {len(known.used)} known differences, {bad} others")
    return bad > 0


if __name__ == "__main__":
    sys.exit(main())
