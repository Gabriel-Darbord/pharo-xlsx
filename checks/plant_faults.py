"""Show that the checks find faults: plant one fault at a time in the work of the library.

    python -I plant_faults.py ORIGINALS WORK

WORK is the folder that scripts/check.sh fills. The script takes the files of a few workbooks, and first
expects each check to accept them. Then it plants a fault in one of them, and expects the check to refuse
it. The faults of the edits of rows, columns and sheets are those that a program makes when it forgets a
part: the number of the sheet of a local name, a text that looks like a reference, a drawing, a result.
"""

import functools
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
# Its first sheet has a drawing below and right of the edits, and three names of its own.
WORKBOOK_WITH_DRAWING = "ExcelWithAttachments.xlsm"
# The workbook whose result is wrong in the file, so that LibreOffice must compute it.
CONTROL = "recalculated.xlsx"
# It computes NOW()-TODAY().
WORKBOOK_WITH_TIME = "LIBRE_OFFICE-128382-0.xlsx"


def change_once(text, pattern, change):
    text, count = re.subn(pattern, change, text, count=1)
    assert count == 1, f"{pattern} is not there"
    return text


def read(path):
    with zipfile.ZipFile(path) as archive:
        return {each: archive.read(each) for each in archive.namelist()}


def write(path, parts):
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as archive:
        for name, data in parts.items():
            archive.writestr(name, data)


def in_member(name, pattern, change):
    """A fault in one part of the copy that the library saved."""

    def plant(folder):
        path = folder / "edited" / "string" / WORKBOOK
        parts = read(path)
        parts[name] = change_once(parts[name].decode(), pattern, change).encode()
        write(path, parts)

    return plant


def old_part(kind, name):
    """A part of a workbook that an edit changed, as it was before."""

    def plant(folder):
        path = folder / "operations" / kind / WORKBOOK_WITH_DRAWING
        parts, before = read(path), read(folder / "originals" / WORKBOOK_WITH_DRAWING)
        assert parts[name] != before[name], f"the edit did not change {name}"
        parts[name] = before[name]
        write(path, parts)

    return plant


def old_numbers_of_sheets(folder):
    """The sheets have their new order, and the local names still have the old numbers of their sheets."""
    path = folder / "operations" / "sheetMoved" / WORKBOOK_WITH_DRAWING
    parts, name = read(path), "xl/workbook.xml"
    before = re.findall(rb' localSheetId="\d+"', read(folder / "originals" / WORKBOOK_WITH_DRAWING)[name])
    after = re.sub(rb' localSheetId="\d+"', lambda _: before.pop(0), parts[name])
    assert after != parts[name], "the numbers are the same"
    parts[name] = after
    write(path, parts)


def in_sequence(find):
    """A fault in the first workbook of the random edits where find, which gets the old and the new parts, plants one."""

    def plant(folder):
        for path in sorted((folder / "sequences-edited").glob("*.xls[xm]"), key=lambda each: int(each.stem)):
            parts = read(path)
            before = dict(parts)
            find(read(folder / "sequences" / path.name), parts)
            if parts != before:
                write(path, parts)
                return
        raise AssertionError("no workbook can have this fault")

    return plant


def in_a_sheet(pattern, change):
    def find(_, parts):
        for name in sorted(parts):
            if name.startswith("xl/worksheets/sheet"):
                text, count = re.subn(pattern, change, parts[name].decode(), count=1)
                if count:
                    parts[name] = text.encode()
                    return

    return in_sequence(find)


def a_drawing_left_behind(old, new):
    for name in sorted(new):
        if re.fullmatch(r"xl/drawings/drawing\d+\.xml", name) and name in old and old[name] != new[name]:
            new[name] = old[name]
            return


def an_old_formula_of_totals(old, new):
    pattern = rb"<totalsRowFormula>[^<]*</totalsRowFormula>"
    for name in sorted(new):
        if name.startswith("xl/tables/table") and name in old:
            before, after = re.search(pattern, old[name]), re.search(pattern, new[name])
            if before and after and before[0] != after[0]:
                new[name] = new[name].replace(after[0], before[0])
                return


def a_blank_row_with_a_record(old, new):
    for name in sorted(new):
        if name.startswith("xl/tables/table") and b' insertRow="1"' in old.get(name, b"") and b" insertRow=" not in new[name]:
            new[name] = new[name].replace(b"<table ", b'<table insertRow="1" ', 1)
            return


def a_wrong_number_of_a_sheet(_, parts):
    text, name = parts["xl/workbook.xml"].decode(), "xl/workbook.xml"
    if text.count("<sheet ") > 1:
        change = lambda match: f' localSheetId="{int(match[1]) - 1 if int(match[1]) else 1}"'  # noqa: E731
        parts[name] = re.sub(r' localSheetId="(\d+)"', change, text, count=1).encode()


def a_refusal_more(folder):
    path = folder / "operations" / "operations.tsv"
    line = rf"(?m)^({re.escape(WORKBOOK_WITH_DRAWING)}\tcolumnsAdded)\tOK\t(.*)\t.*$"
    path.write_text(change_once(path.read_text(encoding="utf-8"), line, r"\1\tREFUSED\t\2\tI do not want to"), encoding="utf-8")


def in_dump(pattern, change):
    """A fault in what the library read."""

    def plant(folder):
        path = folder / "pharo" / (WORKBOOK + ".txt")
        path.write_text(change_once(path.read_text(encoding="utf-8"), pattern, change), encoding="utf-8")

    return plant


def in_results(folder):
    """A result that is not the one of Excel, and that no list explains."""
    path = folder / "results.tsv"
    line = f"{WORKBOOK}\tSheet1!A1\tother\t1\t2\t1+1\n"
    path.write_text(line + path.read_text(encoding="utf-8"), encoding="utf-8")


def with_a_number(parts):
    """The first sheet with a formula whose result is a number."""
    names = (each for each in sorted(parts) if each.startswith("xl/worksheets/sheet"))
    return next((each for each in names if re.search(rb"</f><v>\d+</v>", parts[each])), None)


def in_computed(pattern, change):
    """A fault in a result that the library computed."""

    def plant(folder):
        path = next(each for each in (folder / "inputs").glob("*.xls[xm]") if each.name not in (CONTROL, WORKBOOK_WITH_TIME))
        parts = read(path)
        name = with_a_number(parts)
        parts[name] = change_once(parts[name].decode(), pattern, change).encode()
        write(path, parts)

    return plant


def a_second_late(folder):
    """The library computed NOW a second later than LibreOffice."""
    path = folder / "inputs" / WORKBOOK_WITH_TIME
    parts = read(path)
    later = lambda match: match[1] + repr(float(match[2]) + 1 / 86400)  # noqa: E731
    parts[SHEET] = change_once(parts[SHEET].decode(), r"(>NOW\(\)-TODAY\(\)</f><v>)([^<]+)", later).encode()
    write(path, parts)


def not_computed_again(folder):
    """LibreOffice gave back the results of the file."""
    shutil.copy(folder / "inputs" / CONTROL, folder / "inputs" / "computed" / CONTROL)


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
    ("outcomes", "nothing", None),
    ("outcomes", "an edit that is refused without need", a_refusal_more),
    ("moves", "nothing", None),
    ("moves", "a local name with the old number of its sheet", old_numbers_of_sheets),
    ("moves", "a drawing left behind when columns moved", old_part("columnsAdded", "xl/drawings/drawing1.xml")),
    ("moves", "a drawing left behind when rows moved", old_part("rowsAdded", "xl/drawings/drawing1.xml")),
    ("sequences", "nothing", None),
    ("sequences", "a local name with the number of another sheet", in_sequence(a_wrong_number_of_a_sheet)),
    ("sequences", "a text in a formula that moved as a reference", in_a_sheet(r"(<f[^>]*>[^<\"]*\"[^\"<]*![A-Z]+)(\d+)", day_after)),
    ("sequences", "a drawing left behind", in_sequence(a_drawing_left_behind)),
    ("sequences", "the old formula of the totals of a table", in_sequence(an_old_formula_of_totals)),
    ("sequences", "a table with a record that still says it has none", in_sequence(a_blank_row_with_a_record)),
    ("sequences", "a result that is no longer true", in_a_sheet(r"</f></c>", "</f><v>1</v></c>")),
    ("results", "nothing", None),
    ("results", "a result that is not the one of Excel", in_results),
]
FAULTS_WITH_LIBREOFFICE = [
    ("computed", "nothing", None),
    ("computed", "a result one too large", in_computed(r"(</f><v>)(\d+)", day_after)),
    ("computed", "a result that is not there", in_computed(r"</f><v>\d+</v>", "</f>")),
    ("computed", "a time one second late", a_second_late),
    ("computed", "a LibreOffice that does not compute", not_computed_again),
]
NUMBER_OF_SEQUENCES = 10


def copy_lines(source, target, names):
    lines = source.read_text(encoding="utf-8").splitlines()
    target.write_text("\n".join(line for line in lines if line.split("\t")[0] in names) + "\n", encoding="utf-8")


def copy_work(originals, work, folder):
    for kind in ("number", "string", "formula", "added"):
        (folder / "edited" / kind).mkdir(parents=True)
        shutil.copy(work / "edited" / kind / WORKBOOK, folder / "edited" / kind)
    copy_lines(work / "edited" / "edits.tsv", folder / "edited" / "edits.tsv", [WORKBOOK])
    for program in ("pharo", "openpyxl"):
        (folder / program).mkdir()
        shutil.copy(work / "dumps" / program / (WORKBOOK + ".txt"), folder / program)
    (folder / "originals").mkdir()
    shutil.copy(originals / WORKBOOK_WITH_DRAWING, folder / "originals")
    for path in (work / "operations").glob("*/" + WORKBOOK_WITH_DRAWING):
        target = folder / "operations" / path.parent.name
        target.mkdir(parents=True)
        shutil.copy(path, target)
    copy_lines(work / "operations" / "operations.tsv", folder / "operations" / "operations.tsv", [WORKBOOK_WITH_DRAWING])
    for name in ("sequences", "sequences-edited"):
        (folder / name).mkdir()
        for number in range(1, NUMBER_OF_SEQUENCES + 1):
            for path in (work / name).glob(f"{number}.*"):
                shutil.copy(path, folder / name)
    shutil.copy(work / "sequences" / "seed.txt", folder / "sequences")
    shutil.copy(work / "results.tsv", folder / "results.tsv")
    if (work / "inputs" / "computed").exists():
        (folder / "inputs" / "computed").mkdir(parents=True)
        for name in (CONTROL, WORKBOOK_WITH_TIME, first_with_a_number(work / "inputs")):
            shutil.copy(work / "inputs" / name, folder / "inputs")
            shutil.copy(work / "inputs" / "computed" / (Path(name).stem + ".xlsx"), folder / "inputs" / "computed")


@functools.cache
def first_with_a_number(folder):
    paths = sorted(folder.glob("*.xls[xm]"), key=lambda each: (each.stat().st_size, each.name))
    return next(each.name for each in paths if each.name != CONTROL and with_a_number(read(each)))


def run(check, originals, folder):
    arguments = {
        "edits": ["compare_edits.py", originals, folder / "edited"],
        "dumps": ["compare_dumps.py", folder / "pharo", folder / "openpyxl"],
        "outcomes": ["compare_outcomes.py", folder / "operations", HERE / "outcomes.tsv"],
        "moves": ["compare_moves.py", originals, folder / "operations"],
        "sequences": ["compare_sequences.py", folder / "sequences", folder / "sequences-edited"],
        "results": ["compare_results.py", folder / "results.tsv", originals, HERE / "known-results.tsv"],
        "computed": ["compare_computed.py", folder / "inputs", folder / "inputs" / "computed", HERE / "known-computed.tsv"],
    }[check]
    return subprocess.run([sys.executable, "-I", HERE / arguments[0], *arguments[1:]], capture_output=True, text=True)


def main():
    originals, work = map(Path, sys.argv[1:3])
    wrong = 0
    faults = FAULTS + (FAULTS_WITH_LIBREOFFICE if (work / "inputs" / "computed").exists() else [])
    for check, name, plant in faults:
        with tempfile.TemporaryDirectory() as folder:
            folder = Path(folder)
            copy_work(originals, work, folder)
            if plant:
                plant(folder)
            result = run(check, originals, folder)
        # A check that crashes finds nothing.
        found = result.returncode == 1 and "Traceback" not in result.stderr
        right = found if plant else result.returncode == 0
        wrong += not right
        print(f"{check}: {name}: {'found' if found else 'accepted'}{'' if right else ', which is WRONG ' + result.stdout + result.stderr}")
    print(f"{len(faults)} runs, {wrong} wrong")
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main())
