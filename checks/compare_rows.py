"""Compare workbooks where XLSXEditCheck added or removed rows with the original ones.

    python -I compare_rows.py ORIGINALS EDITED

EDITED is the folder that XLSXEditCheck wrote, with the file rows.tsv. This
script moves the rows of the original workbook itself, with openpyxl and its own
rules for the references of formulas, and expects to read the same in the copy:
values, formulas, formats, heights, merged cells, names, tables, links, comments,
conditional formats, data validations, the formulas of charts and the places of
drawings. A result of a formula may only be the old one or absent. A part that
says nothing of the rows has the same bytes.
"""

import re
import sys
import warnings
import zipfile
from collections import Counter
from multiprocessing import Pool
from pathlib import Path

import openpyxl
from openpyxl.cell.cell import MergedCell
from openpyxl.formula import Tokenizer
from openpyxl.utils import range_boundaries
from openpyxl.worksheet.formula import ArrayFormula, DataTableFormula

LAST_ROW = 1048576
NUMBER_OF_ROWS = 2
CORNER = re.compile(r"^(\$?[A-Za-z]{1,3})?(\$?)(\d+)?$")
MAY_CHANGE = re.compile(
    r"^/\[content_types\]\.xml$|/calcchain\.xml$|/_rels/workbook[^/]*\.rels$|/workbook[^/]*\.xml$|/worksheets/|/charts/"
    r"|/drawings/|/tables/|comments?\d*|/pivottables/|/pivotcache/|/ctrlprops/|/connections\.xml$",
    re.IGNORECASE,
)


class Move:
    """The change of the rows of one sheet: added before a row, or removed from it."""

    def __init__(self, kind, sheet, row):
        self.adds = kind == "rowsAdded"
        self.sheet = sheet
        self.row = row

    def rows(self, top, bottom):
        """The first and the last row afterwards, or None when all are gone."""
        if top == 1 and bottom == LAST_ROW:
            return top, bottom
        number, row = NUMBER_OF_ROWS, self.row
        if self.adds:
            moved = top + number * (top >= row), bottom + number * (bottom >= row)
            return moved[0], min(moved[1], LAST_ROW)
        after = row + number
        first = top if top < row else max(top - number, row)
        last = bottom if bottom < row else (bottom - number if bottom >= after else row - 1)
        if bottom == LAST_ROW:
            last = LAST_ROW
        return (first, last) if first <= last else None

    def reference(self, text, sheet):
        """A reference of a formula in the sheet, such as Data!$A$1:B2."""
        prefix, mark, cells = text.rpartition("!")
        name = prefix.strip("'").replace("''", "'") if mark else sheet
        if name is None or name.lower() != self.sheet.lower():
            return text
        corners = [CORNER.match(part) for part in cells.split(":")]
        if len(corners) > 2 or not all(match and match[0] for match in corners):
            return text
        if any(match[3] is None for match in corners):
            return text
        rows = [int(match[3]) for match in corners]
        moved = self.rows(min(rows), max(rows))
        if moved is None:
            return "#REF!"
        if rows[0] > rows[-1]:
            moved = moved[::-1]
        ends = [f"{match[1] or ''}{match[2]}{row}" for match, row in zip(corners, moved)]
        return prefix + mark + ":".join(ends)

    def formula(self, text, sheet):
        tokens = Tokenizer(text if text.startswith("=") else "=" + text)
        return "".join(
            self.reference(token.value, sheet) if token.subtype == "RANGE" else token.value
            for token in tokens.items
        )

    def areas(self, text, sheet):
        """A list of areas with spaces between them."""
        areas = str(text).split()
        if sheet == self.sheet:
            areas = [self.reference(area, sheet) for area in areas]
        return sorted(one_area(area) for area in areas if area != "#REF!")

    def place(self, row, sheet):
        if sheet != self.sheet:
            return row
        moved = self.rows(row, row)
        return moved and moved[0]


class Same:
    """No change, to describe the copy with the same code as the original."""

    def formula(self, text, sheet):
        return Move("rowsAdded", "", 1).formula(text, "x")

    def areas(self, text, sheet):
        return sorted(one_area(area) for area in str(text).split())

    def place(self, row, sheet):
        return row


def content(cell, move, sheet):
    value = cell.value
    if isinstance(value, ArrayFormula):
        return "array", move.areas(value.ref, sheet), move.formula(value.text or "=", sheet)
    if isinstance(value, DataTableFormula):
        return "data table", value.ref
    if cell.data_type == "f":
        return "formula", move.formula(value, sheet)
    return type(value).__name__, value


def one_area(area):
    """B2 for B2:B2."""
    first, _, last = area.partition(":")
    return first if first == last else area


def describe(book, results, move):
    """All that openpyxl knows of the workbook and that depends on the rows. The
    set has the cells that it does not read as they are: it gives a style of its
    own to the cells inside a merged area, and does not say that a cell holds a
    result of an array formula."""
    found, uncertain = {}, set()
    for sheet in book.worksheets:
        name = sheet.title
        for (row, column), cell in sheet._cells.items():
            place = move.place(row, name)
            if place is None:
                continue
            if isinstance(cell, MergedCell):
                uncertain.add(("cell", name, place, column))
            if isinstance(cell.value, ArrayFormula):
                left, top, right, bottom = range_boundaries(cell.value.ref)
                uncertain.update(
                    ("cell", name, move.place(line, name), each)
                    for line in range(top, bottom + 1)
                    for each in range(left, right + 1)
                    if (line, each) != (row, column)
                )
            if cell.value is not None or cell.has_style:
                found["cell", name, place, column] = (
                    content(cell, move, name),
                    cell.number_format,
                    cell.font.name,
                    cell.font.b,
                    cell.fill.fgColor.rgb if isinstance(cell.fill.fgColor.rgb, str) else None,
                )
            if cell.comment:
                found["comment", name, place, column] = cell.comment.text
            if cell.hyperlink:
                found["link", name, place, column] = cell.hyperlink.target or cell.hyperlink.location
        for row, dimension in sheet.row_dimensions.items():
            place = move.place(row, name)
            if place and dimension.height is not None:
                found["height", name, place] = dimension.height
        merged = [move.areas(area, name) for area in sheet.merged_cells.ranges]
        found["merged", name] = sorted(area[0] for area in merged if area and ":" in area[0])
        found["rules", name] = sorted(
            (move.areas(rule.sqref, name), len(rule.rules))
            for rule in sheet.conditional_formatting
            if move.areas(rule.sqref, name)
        )
        found["validations", name] = sorted(
            move.areas(each.sqref, name)
            for each in sheet.data_validations.dataValidation
            if move.areas(each.sqref, name)
        )
        found["filter", name] = move.areas(sheet.auto_filter.ref or "", name)
        found["tables", name] = sorted((key, move.areas(table.ref, name)) for key, table in dict.items(sheet.tables))
        for key, each in sheet.defined_names.items():
            found["name", name, key] = move.formula(each.value or "", None)
        found["print area", name] = move.formula(sheet.print_area.replace("$", ""), None) if sheet.print_area else ""
    for key, each in book.defined_names.items():
        found["name", None, key] = move.formula(each.value or "", None)
    for sheet in results.worksheets:
        for (row, column), cell in sheet._cells.items():
            place = move.place(row, sheet.title)
            if place and cell.value is not None:
                found["result", sheet.title, place, column] = cell.value
    return found, uncertain


def members(path):
    with zipfile.ZipFile(path) as archive:
        return {name.replace("\\", "/"): read(archive, name) for name in archive.namelist()}


def read(archive, name):
    try:
        return archive.read(name)
    except zipfile.BadZipFile:
        return b"damaged"


def chart_formulas(parts, move):
    found = []
    for name in sorted(parts):
        if re.search(r"/charts/chart[^/]*\.xml$", name):
            for text in re.findall(rb"<(?:\w+:)?f>([^<]*)</", parts[name]):
                text = text.decode().replace("&apos;", "'").replace("&quot;", '"').replace("&amp;", "&")
                found.append((name, move.formula(text, None)))
    return found


def load(path):
    return openpyxl.load_workbook(path), openpyxl.load_workbook(path, data_only=True)


def check_archives(original, copy, move):
    old, new = members(original), members(copy)
    for name, data in old.items():
        if name not in new:
            if not name.lower().endswith("calcchain.xml"):
                yield f"the part {name} is lost"
        elif new[name] != data and not MAY_CHANGE.search("/" + name):
            yield f"the part {name} changed"
    for one, other in zip(chart_formulas(old, move), chart_formulas(new, Same())):
        if one != other:
            yield f"a chart has {other} instead of {one}"


def check(task):
    original, copy, kind, sheet, row = task
    warnings.simplefilter("ignore")
    move = Move(kind, sheet, int(row))
    problems = list(check_archives(original, copy, move))
    try:
        before = load(original)
    except Exception:
        return original.name, kind, "not read by openpyxl", problems
    if sheet not in before[0].sheetnames:
        return original.name, kind, "not read by openpyxl", problems
    try:
        expected, uncertain = describe(*before, move)
        found, others = describe(*load(copy), Same())
    except Exception as error:
        return original.name, kind, "compared", problems + [f"{type(error).__name__}: {error}"]
    for key in sorted((expected.keys() | found.keys()) - uncertain - others, key=str):
        one, other = expected.get(key), found.get(key)
        if one != other and not (key[0] == "result" and other is None):
            problems.append(f"{key}: {other!r} instead of {one!r}")
    return original.name, kind, "compared", problems


def main():
    originals, edited = map(Path, sys.argv[1:3])
    counts, tasks = Counter(), []
    for line in (edited / "rows.tsv").read_text(encoding="utf-8").splitlines():
        fields = line.split("\t")
        if len(fields) < 5 or fields[1] not in ("rowsAdded", "rowsRemoved"):
            continue
        name, kind, status, sheet, row = fields[:5]
        counts[kind, status] += 1
        if status == "OK":
            tasks.append((originals / name, edited / kind / name, kind, sheet, row))
    tasks.sort(key=lambda task: -task[0].stat().st_size)
    wrong = 0
    with Pool(3) as pool:
        for name, kind, status, problems in pool.imap_unordered(check, tasks):
            counts[kind, status] += 1
            if problems:
                wrong += 1
                print(f"{name} {kind}: {len(problems)} differences")
                for problem in problems[:5]:
                    print("   ", problem[:400])
    for (kind, status), count in sorted(counts.items()):
        print(kind, status, count)
    print(f"{wrong} copies with a problem")
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main())
