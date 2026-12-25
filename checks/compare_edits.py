"""Compare workbooks that XLSXEditCheck changed with the original ones.

    python -I compare_edits.py ORIGINALS EDITED

EDITED is the folder that XLSXEditCheck wrote, with the file edits.tsv. For each
copy, this script checks that:

- each part that the edit does not concern has the same bytes;
- the changed sheet differs only at the changed cell, byte for byte. The
  dimension of the sheet and the spans of the row may grow;
- the other sheets and the other cells differ only by results of formulas that
  were removed, and the workbook asks for a calculation then;
- no formula that names the changed cell keeps its old result;
- openpyxl reads the new value, and all the old values, formulas and formats.
"""

import re
import sys
import warnings
import zipfile
from collections import Counter
from multiprocessing import Pool
from pathlib import Path

import openpyxl
from openpyxl.formula import Tokenizer
from openpyxl.utils import column_index_from_string, range_boundaries
from openpyxl.utils.cell import coordinate_to_tuple
from openpyxl.utils.datetime import MAC_EPOCH, WINDOWS_EPOCH, from_excel

VALUES = {
    "number": 123456.75,
    "string": "edited & <saved>",
    "formula": "=SUM(1,2)*3",
    "added": "edited & <saved>",
}
CELL = rb"<((?:\w+:)?)c(?=[\s/>])[^>]*?(?:/>|>.*?</\1c>)"
ROW_OR_CELL = rb"<(?:\w+:)?row(?=[\s/>])[^>]*>|<((?:\w+:)?)(c)(?=[\s/>])[^>]*?(?:/>|>.*?</\1c>)"
RESULT = re.compile(
    rb"<(?:\w+:)?v(?: [^>]*)?>[^<]*</(?:\w+:)?v>|<(?:\w+:)?v ?/>"
    rb"| t=(?:\"\w*\"|'\w*')| vm=(?:\"\w*\"|'\w*')"
)

SHARED = re.compile(rb"<((?:\w+:)?)f\b(?=[^>]* t=[\"']shared[\"'])[^>]*?(?:/>|>[^<]*</\1f>)")


def members(path):
    with zipfile.ZipFile(path) as archive:
        return {name.replace("\\", "/"): read(archive, name) for name in archive.namelist()}


def read(archive, name):
    try:
        return archive.read(name)
    except zipfile.BadZipFile:
        return b"damaged"


def as_utf8(data):
    """The library writes a changed part in UTF-8."""
    for mark, encoding in ((b"\xff\xfe", "utf-16"), (b"\xfe\xff", "utf-16"), (b"<\0", "utf-16-le")):
        if data.startswith(mark):
            return data.decode(encoding).encode()
    return data


def without_growth(data):
    """The sheet without what may grow when a cell is added."""
    data = re.sub(rb"(<(?:\w+:)?dimension\s[^>]*?ref=)(\"[^\"]*\"|'[^']*')", rb"\1", data, count=1)
    return re.sub(rb"(<(?:\w+:)?row\b[^>]*?) spans=(\"[^\"]*\"|'[^']*')", rb"\1", data)


def split(data, address):
    """The bytes before the cell, the cell and the bytes after it.

    A row or a cell without an address follows the one before it.
    """
    wanted = coordinate_to_tuple(address)
    row = column = 0
    for match in re.finditer(ROW_OR_CELL, data, re.S):
        tag = match.group(0)[: match.group(0).index(b">")]
        place = re.search(rb"\sr=[\"']([A-Z]*)(\d+)[\"']", tag)
        if match.group(2) is None:
            row, column = int(place.group(2)) if place else row + 1, 0
            continue
        column = column_index_from_string(place.group(1).decode()) if place else column + 1
        if (row, column) == wanted:
            return data[: match.start()], match.group(0), data[match.end() :]
    return data, None, b""


def without_results(data):
    """The sheet without the results of its formulas. An array formula fills other cells too.

    When the first cell of a shared formula changes, another cell takes the text of
    the formula. So it is left out here too, and openpyxl compares the formulas.
    """

    def strip(match):
        return RESULT.sub(b"", SHARED.sub(b"", match.group(0)))

    return re.sub(CELL, strip, data, flags=re.S)


def sheet_problem(old, new, address, kind):
    """What differs in the changed sheet apart from the cell, or nothing."""
    old, new = without_growth(as_utf8(old)), without_growth(new)
    before, _, after = split(old, address)
    new_before, cell, new_after = split(new, address)
    if cell is None:
        return "the changed cell is not in the sheet"
    if kind == "added":
        if new_before + new_after == old:
            return None
        rest = without_empty_rows(new_before + new_after)
        if rest == without_empty_rows(old):
            return None
    elif (before, after) == (new_before, new_after):
        return None
    elif without_results(before) + without_results(after) == without_results(new_before) + without_results(new_after):
        return None
    if kind == "added" and without_results(without_empty_rows(old)) == without_results(rest):
        return None
    return "the sheet differs in more than the changed cell"


def without_empty_rows(data):
    data = re.sub(rb"<((?:\w+:)?)row\b[^>]*?(?:/>|></\1row>)", b"", data)
    return re.sub(rb"<((?:\w+:)?)sheetData(?:\s*/>|></\1sheetData>)", b"", data)


def part_problems(old, new, sheet, address, kind):
    """The problems of the parts, and whether a result was removed."""
    problems, removed = [], False
    names = {name for name in old if not name.endswith("/")}
    lost = names - set(new)
    chain = {name for name in lost if name.lower().endswith("calcchain.xml")}
    if lost - chain:
        problems.append(f"lost parts {sorted(lost - chain)}")
    if set(new) - set(old):
        problems.append(f"new parts {sorted(set(new) - set(old))}")
    for name in sorted(names & set(new)):
        if old[name] == new[name]:
            continue
        if name.lower() == sheet.lower():
            problem = sheet_problem(old[name], new[name], address, kind)
            if problem:
                problems.append(problem)
            removed |= new[name].count(b"v>") < old[name].count(b"v>") - 2
        elif "worksheets/" in name.lower() and without_results(as_utf8(old[name])) == without_results(new[name]):
            removed = True
        elif name.lower().endswith("workbook.xml") or b"calcPr" in new[name]:
            pattern = rb"<(?:\w+:)?calcPr[^>]*>| fullCalcOnLoad=\"1\""
            if re.sub(pattern, b"", as_utf8(old[name])) != re.sub(pattern, b"", new[name]):
                problems.append(f"{name} differs in more than the calculation")
            if b'fullCalcOnLoad="1"' not in new[name]:
                problems.append(f"{name} does not ask for a calculation")
        elif chain and (name.endswith("workbook.xml.rels") or name == "[Content_Types].xml"):
            dropped = re.sub(rb"<[^<>]*calcChain[^<>]*>", b"", as_utf8(old[name]))
            if dropped != new[name]:
                problems.append(f"{name} lost more than the order of the calculation")
        else:
            problems.append(f"{name} has other bytes")
    return problems, removed


def load(path, data_only):
    with warnings.catch_warnings():
        warnings.simplefilter("ignore")
        return openpyxl.load_workbook(path, data_only=data_only, keep_links=False)


def formula_text(value):
    return getattr(value, "text", None) or value


def cells(book):
    """The cells with a value. Asking openpyxl for its rows would visit the empty cells too."""
    found = {}
    for sheet in book.worksheets:
        for cell in sheet._cells.values():
            value = cell.value
            if value is None:
                continue
            if not isinstance(value, (str, int, float, bool)):
                value = repr(vars(value)) if hasattr(value, "ref") else str(value)
            found[sheet.title, cell.coordinate] = (cell.data_type, value, cell.number_format)
    return found


def reads(formula, home, title, address):
    """Whether the formula names the cell. Names and tables are not followed here."""
    column, row, _, _ = range_boundaries(address)
    try:
        items = Tokenizer(formula).items
    except Exception:
        return False
    for item in items:
        if item.type != "OPERAND" or item.subtype != "RANGE":
            continue
        sheet, _, area = item.value.rpartition("!")
        sheet = sheet.strip("'").replace("''", "'") or home
        if sheet.lower() != title.lower():
            continue
        try:
            left, top, right, bottom = range_boundaries(area)
        except (ValueError, TypeError):
            continue
        if (left or 1) <= column <= (right or 16384) and (top or 1) <= row <= (bottom or 1048576):
            return True
    return False


def reading_problems(old, results_old, copy, sheet_name, address, kind):
    """What openpyxl reads in another way than before the edit."""
    new, results_new = cells(load(copy, False)), cells(load(copy, True))
    old, results_old = dict(old), dict(results_old)
    key = (sheet_name, address)
    problems = []
    if key not in new:
        return ["openpyxl does not find the new value"]
    dates = [str(from_excel(VALUES["number"], epoch)) for epoch in (WINDOWS_EPOCH, MAC_EPOCH)]
    is_date = kind == "number" and new[key][0] == "d" and new[key][1] in dates
    if new[key][1] != VALUES[kind] and not is_date:
        problems.append(f"openpyxl reads {new[key][1]!r}")
    old.pop(key, None)
    new.pop(key)
    # An array formula keeps its results in cells without a formula.
    differences = {each for each in old.keys() | new.keys() if old.get(each) != new.get(each)}
    results_old.pop(key, None)
    results_new.pop(key, None)
    arrays = [
        (each[0], range_boundaries(match.group(1)))
        for each, (kind_, value, _) in old.items()
        if isinstance(value, str) and (match := re.search(r"'ref': '([A-Z0-9:]+)'", value))
    ]
    for each in differences:
        column, row, _, _ = range_boundaries(each[1])
        if not any(s == each[0] and l <= column <= r and t <= row <= b for s, (l, t, r, b) in arrays):
            problems.append(f"openpyxl reads {each} as {new.get(each)}, not {old.get(each)}")
    formulas = {each for each, (type_, _, _) in old.items() if type_ == "f"}
    kept = 0
    for each, value in results_old.items():
        if results_new.get(each) == value:
            kept += each in formulas
            if each in formulas and reads(str(formula_text(old[each][1])), each[0], *key):
                problems.append(f"{each} keeps an old result of {old[each][1]}")
        elif each not in formulas and each not in differences:
            problems.append(f"{each} lost its value {value}")
        elif results_new.get(each) is not None and each in formulas:
            problems.append(f"{each} has another result")
    return problems[:5]


def check_workbook(task):
    """The counts and the messages of all the copies of one workbook."""
    original, edited, edits = task
    counts, messages = Counter(), []
    parts = members(original)
    try:
        book = load(original, False)
        # openpyxl finds no sheet in the strict variant of the format.
        old = cells(book) if book.worksheets else None
        results_old = cells(load(original, True))
    except Exception:
        old = None
    for kind, part, address, title in edits:
        copy = edited / kind / original.name
        problems, removed = part_problems(parts, members(copy), part, address, kind)
        counts[kind, "with results removed"] += removed
        if old is None:
            counts[kind, "not read by openpyxl"] += 1
        else:
            try:
                problems += reading_problems(old, results_old, copy, title, address, kind)
            except Exception as error:
                problems.append(f"openpyxl fails: {type(error).__name__} {error}")
        if problems:
            messages.append(f"{original.name}\t{kind}\t{part}!{address}\t{'; '.join(problems)[:600]}")
    return counts, messages


def main(originals, edited, processes=3):
    counts, edits = Counter(), {}
    for line in (edited / "edits.tsv").read_text(encoding="utf-8").splitlines():
        name, kind, status, *rest = line.split("\t")
        counts[kind, status] += 1
        if status == "OK":
            edits.setdefault(name, []).append((kind, *rest))
    # The largest workbooks come first and in two halves, so that no process works alone at the end.
    sizes = {name: (originals / name).stat().st_size for name in edits}
    tasks = []
    for name in sorted(edits, key=lambda name: -sizes[name]):
        halves = (edits[name][:2], edits[name][2:]) if sizes[name] > 2_000_000 else (edits[name],)
        tasks += [(originals / name, edited, half) for half in halves if half]
    failures = 0
    with Pool(processes) as pool:
        for found, messages in pool.imap_unordered(check_workbook, tasks):
            counts += found
            failures += len(messages)
            for message in messages:
                print(message)
    for kind in VALUES:
        print(kind, {status: number for (each, status), number in counts.items() if each == kind})
    print(f"{failures} copies with a problem")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main(Path(sys.argv[1]), Path(sys.argv[2])))
