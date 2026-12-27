"""Compare what the library and Apache POI make of the same edits.

    python -I compare_poi.py SIMPLE ANSWERS PHARO POI

random_edits.py --simple wrote SIMPLE, with one edit for each workbook. ANSWERS is the folder where
XLSXSequenceCheck wrote its workbooks and its answers. PHARO and POI are the dumps of PoiDump.java for the
workbooks of the library and for those of PoiEdit.java.

POI does not do all that the edit asks for. The three rules of explained() and the one of broken() say what
it leaves, and no other difference is accepted:

- it writes whole rows and columns as cells: $A:$A becomes $A$1:$A$1048576, less what moved.
- it drops the merged cells that lose a column or a row, and does not grow those that gain one.
- it does not follow the new name of a sheet in a name that belongs to another sheet.
- it removes cells that a formula needs, and the formula then holds #REF! or the name of no sheet. The
  library refuses such an edit.
"""

import json
import re
import sys
import warnings
from collections import Counter
from pathlib import Path

import openpyxl

sys.path.insert(0, str(Path(__file__).resolve().parent))
from compare_sequences import ESCAPED, normal  # noqa: E402


def read(path):
    """The sheets, the names, the merged cells and the cells. A formula stands for its result."""
    found, sheet = {}, None
    for line in path.read_text(encoding="utf-8").splitlines():
        fields = [ESCAPED.sub(lambda match: chr(int(match[1], 16)), each) for each in line.split("\t")]
        if fields[0] == "S":
            sheet = fields[1]
            found["sheets"] = [*found.get("sheets", []), fields[1:]]
        elif fields[0] == "N":
            found["name", fields[1], fields[2]] = normal(fields[3])
        elif fields[0] == "M":
            found["merged", sheet] = sorted(fields[1].split())
        elif fields[0] == "C":
            formula = fields[5]
            found["cell", sheet, fields[1]] = (normal(formula[1:]) if formula else fields[2:4], fields[4])
        elif fields[0] == "E":
            found["error", sheet, fields[-1]] = line
    return found


WHOLE_COLUMNS = re.compile(r"\$?([A-Z]{1,2})(?:\$[1-9])?:\$?([A-Z]{1,2})(?:\$10485\d\d)?(?![$\w])")
WHOLE_ROWS = re.compile(r"\$[A-D]\$(\d+):\$XF[A-D]\$(\d+)")


def whole(formula):
    """The formula with its whole rows and columns written as POI and the library both can read them."""
    return WHOLE_ROWS.sub(r"$\1:$\2", WHOLE_COLUMNS.sub(r"$\1:$\2", formula))


def moved(area, kind, place, count):
    """Where the rows or the columns of merged cells go, and whether the edit goes through them."""
    first_column, first_row, last_column, last_row = openpyxl.utils.range_boundaries(area)
    by_row = kind.endswith("Rows")
    first, last = (first_row, last_row) if by_row else (first_column, last_column)
    if kind.startswith("insert"):
        inside = first < place <= last
        first, last = first + count * (first >= place), last + count * (last >= place)
    else:
        end = place + count
        inside = first < end and last >= place
        first = first if first < place else max(place, first - count)
        last = last if last < place else max(place - 1, last - count)
    if first > last:
        return None, inside
    corners = (first_column, first, last_column, last) if by_row else (first, first_row, last, last_row)
    left, top, right, bottom = corners
    if left == right and top == bottom:
        return None, inside
    letter = openpyxl.utils.get_column_letter
    return f"{letter(left)}{top}:{letter(right)}{bottom}", inside


def explained(key, one, other, kind, edit, original):
    """Whether POI is known not to do this."""
    sheet, place, count, new_name = edit
    if key[0] == "name" and one and other:
        if key[2] == "_xlnm.Print_Titles":
            return whole(one) == whole(other)
        if kind == "renameSheet" and key[1] not in ("", new_name):
            return one == normal(other.replace(quoted(sheet), quoted(new_name)))
    if key[0] == "merged" and key[1] == sheet and kind[6:] in ("Rows", "Columns"):
        areas = [str(each) for each in original[sheet].merged_cells.ranges]
        after = [moved(each, kind, int(place), int(count)) for each in areas]
        followed = sorted(area for area, _ in after if area)
        return one == followed and any(inside for _, inside in after)
    return False


def quoted(sheet):
    return "'" + sheet.replace("'", "''") + "'"


def broken(path, kind, sheet):
    """Whether a formula of POI's workbook lost what it refers to."""
    text = path.read_text(encoding="utf-8")
    if kind == "removeSheet":
        formulas = [value for key, value in read(path).items() if key[0] in ("cell", "name")]
        named = (sheet + "!", quoted(sheet) + "!")
        return any(each in str(value) or each in value[0] for value in formulas for each in named)
    return "#REF!" in text


def main():
    warnings.simplefilter("ignore")
    simple, answers, library, poi = map(Path, sys.argv[1:5])
    counts, wrong = Counter(), 0
    for line in (simple / "edits.tsv").read_text(encoding="utf-8").splitlines():
        name, kind, *rest = line.split("\t")
        answer = json.loads((answers / name).with_suffix(".json").read_text(encoding="utf-8"))
        by_poi = poi / (name + ".txt")
        problems = []
        if answer != [None]:
            outcome = "refused by both"
            if by_poi.exists():
                outcome = "refused, and broken by POI"
                if not broken(by_poi, kind, rest[0]):
                    problems = [f"refused, but POI breaks nothing: {answer}"]
        elif not by_poi.exists():
            outcome, problems = "refused by POI", ["POI refuses it"]
        else:
            one, other = read(library / (name + ".txt")), read(by_poi)
            different = [key for key in one.keys() | other.keys() if one.get(key) != other.get(key)]
            original = openpyxl.load_workbook(simple / name) if different else None
            unexplained = [
                key
                for key in sorted(different, key=str)
                if not explained(key, one.get(key), other.get(key), kind, rest, original)
            ]
            outcome = "the same but for what POI leaves" if different else "the same"
            problems = [f"{key}: {one.get(key)} and in POI {other.get(key)}" for key in unexplained]
        counts[kind, outcome] += 1
        if problems:
            wrong += 1
            print(f"{name} {kind} {rest}: {len(problems)} problems")
            for each in problems[:4]:
                print(f"    {each}"[:400])
    for (kind, outcome), count in sorted(counts.items()):
        print(kind, outcome, count)
    # A library that refuses everything does not pass.
    kinds = {kind for kind, _ in counts}
    idle = [kind for kind in kinds if not any(counts[kind, each] for each in ("the same", "the same but for what POI leaves"))]
    print(f"{sum(counts.values())} edits, {wrong} with a problem, {len(idle)} kinds that never worked {idle or ''}")
    return 1 if wrong or idle or len(kinds) < 7 else 0


if __name__ == "__main__":
    sys.exit(main())
