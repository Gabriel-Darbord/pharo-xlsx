"""Show that the checks find faults: plant one fault at a time in the work of the library.

    python -I plant_faults.py ORIGINALS WORK

WORK is the folder that scripts/check.sh fills. The script takes the files of one
workbook, and first expects each check to accept them. Then it expects each check to
refuse them with a lost relationship, a date one day wrong and a wrong shared string.
"""

import re
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

HERE = Path(__file__).parent
WORKBOOK = "45544.xlsx"
SHEET = "xl/worksheets/sheet1.xml"


def change_once(text, pattern, change):
    text, count = re.subn(pattern, change, text, count=1)
    assert count == 1, f"{pattern} is not there"
    return text


def in_member(name, pattern, change):
    """A fault in one part of the copy that the library saved."""

    def plant(folder):
        path = folder / "edited" / "string" / WORKBOOK
        with zipfile.ZipFile(path) as archive:
            parts = {each: archive.read(each) for each in archive.namelist()}
        parts[name] = change_once(parts[name].decode(), pattern, change).encode()
        with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as archive:
            for each, data in parts.items():
                archive.writestr(each, data)

    return plant


def in_dump(pattern, change):
    """A fault in what the library read."""

    def plant(folder):
        path = folder / "pharo" / (WORKBOOK + ".txt")
        path.write_text(change_once(path.read_text(encoding="utf-8"), pattern, change), encoding="utf-8")

    return plant


def day_after(match):
    return match[1] + str(int(match[2]) + 1)


def millisecond_day_after(match):
    return match[1] + str(int(match[2]) + 86400000)


FAULTS = [
    ("edits", "nothing", None),
    ("edits", "a lost relationship", in_member("xl/worksheets/_rels/sheet1.xml.rels", r"<Relationship Id=\"rId3\"[^>]*>", "")),
    ("edits", "a date one day wrong", in_member(SHEET, r"(<c r=\"A5\" s=\"93\"><v>)(\d+)", day_after)),
    ("edits", "a wrong shared string", in_member("xl/sharedStrings.xml", "<t>Median</t>", "<t>Medium</t>")),
    ("edits", "a cell with the wrong shared string", in_member(SHEET, r"( t=\"s\"><v>)(\d+)", day_after)),
    ("dumps", "nothing", None),
    ("dumps", "a date one day wrong", in_dump(r"(?m)^(C\tA5\tdate\t)(\d+)", millisecond_day_after)),
    ("dumps", "a wrong shared string", in_dump(r"(?m)^(C\tA4\tstring\tProfile of the Class of 200)7", r"\g<1>8")),
]


def copy_work(work, folder):
    for kind in ("number", "string", "formula", "added"):
        (folder / "edited" / kind).mkdir(parents=True)
        shutil.copy(work / "edited" / kind / WORKBOOK, folder / "edited" / kind)
    lines = (work / "edited" / "edits.tsv").read_text(encoding="utf-8").splitlines()
    chosen = [line for line in lines if line.startswith(WORKBOOK + "\t")]
    (folder / "edited" / "edits.tsv").write_text("\n".join(chosen), encoding="utf-8")
    for program in ("pharo", "openpyxl"):
        (folder / program).mkdir()
        shutil.copy(work / "dumps" / program / (WORKBOOK + ".txt"), folder / program)


def run(check, originals, folder):
    if check == "edits":
        arguments = [HERE / "compare_edits.py", originals, folder / "edited"]
    else:
        arguments = [HERE / "compare_dumps.py", folder / "pharo", folder / "openpyxl"]
    return subprocess.run([sys.executable, "-I", *arguments], capture_output=True, text=True)


def main():
    originals, work = map(Path, sys.argv[1:3])
    wrong = 0
    for check, name, plant in FAULTS:
        with tempfile.TemporaryDirectory() as folder:
            folder = Path(folder)
            copy_work(work, folder)
            if plant:
                plant(folder)
            result = run(check, originals, folder)
        # A check that crashes finds nothing.
        found = result.returncode == 1 and "Traceback" not in result.stderr
        right = found if plant else result.returncode == 0
        wrong += not right
        print(f"{check}: {name}: {'found' if found else 'accepted'}{'' if right else ', which is WRONG ' + result.stdout + result.stderr}")
    print(f"{len(FAULTS)} runs, {wrong} wrong")
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main())
