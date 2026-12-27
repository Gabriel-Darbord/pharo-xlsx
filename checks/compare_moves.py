"""Compare the workbooks where XLSXOperationCheck moved something with the original ones.

    python -I compare_moves.py ORIGINALS EDITED

EDITED is the folder that XLSXOperationCheck wrote, with the file operations.tsv.
The copies have two rows or two columns more or less, a sheet with another name or
at another place, or a table with one more row. This script makes the same change
in what openpyxl reads in the original, with its own rules for formulas, and expects
to read the same in the copy: values, formulas, formats, heights, widths, frozen
panes, merged cells, names, print areas and titles, tables, filters, links, comments,
conditional formats, data validations, the formulas of charts and the places of
drawings. A result of a formula may only be the old one or absent. A part that does
not say where cells are has the same bytes, and each part keeps its relations.
"""

import posixpath
import re
import sys
import warnings
import zipfile
from collections import Counter
from multiprocessing import Pool
from pathlib import Path
from urllib.parse import unquote
from xml.etree import ElementTree

import openpyxl
from openpyxl.cell.cell import MergedCell
from openpyxl.formula import Tokenizer
from openpyxl.formula.translate import Translator
from openpyxl.utils import column_index_from_string, get_column_letter, range_boundaries
from openpyxl.worksheet.formula import ArrayFormula, DataTableFormula

LIMITS = {"rows": 1048576, "columns": 16384}
CORNER = re.compile(r"^(\$?)([A-Za-z]{1,3})?(\$?)(\d+)?$")
KINDS = ("rowsAdded", "rowsRemoved", "columnsAdded", "columnsRemoved", "sheetRenamed", "sheetMoved", "tableGrown")
MAY_CHANGE = re.compile(
    r"^/\[content_types\]\.xml$|/calcchain\.xml$|/_rels/workbook[^/]*\.rels$|/workbook[^/]*\.xml$|/worksheets/|/charts/"
    r"|/chartsheets/|/drawings/|/tables/|comments?\d*|/pivottables/|/pivotcache/|/ctrlprops/|/connections\.xml$",
    re.IGNORECASE,
)
SPREADSHEET = "{http://schemas.openxmlformats.org/spreadsheetml/2006/main}"
RELATION = "{http://schemas.openxmlformats.org/officeDocument/2006/relationships}id"


class Same:
    """No change. The copy is described with it, by the same code as the original."""

    axis = None

    def interval(self, first, last):
        """The first and the last row or column afterwards, or None when all are gone."""
        return first, last

    def title(self, name):
        return name

    def order(self, names):
        return names

    def is_moved(self, sheet):
        return False

    def prefix(self, text):
        """The sheets before the exclamation mark. All get quotes here, as a file may leave them out."""
        name = text.strip("'").replace("''", "'")
        if "[" in name:
            return "'" + name + "'"
        return "'" + ":".join(self.title(each) for each in name.split(":")) + "'"

    def cells(self, text, sheet, home=None):
        """What is after the exclamation mark, such as $A$1:B2."""
        corners = [CORNER.match(part) for part in text.split(":")]
        if not self.is_moved(sheet) or len(corners) > 2 or not all(match and match[0] for match in corners):
            return text
        group = 4 if self.axis == "rows" else 2
        numbers = [number_of(match[group]) for match in corners]
        if None in numbers or (len(corners) == 1 and not (corners[0][2] and corners[0][4])):
            return text
        moved = self.interval(min(numbers), max(numbers))
        if moved is None:
            return "#REF!"
        if numbers[0] > numbers[-1]:
            moved = moved[::-1]
        return ":".join(corner_with(match, self.axis, number) for match, number in zip(corners, moved))

    def reference(self, text, sheet, home=None):
        """A reference of a formula in the sheet, such as Data!$A$1:B2."""
        lost = "#REF!" if text.endswith("!#REF!") else ""
        prefix, mark, cells = (text[: -len("!#REF!")], "!", lost) if lost else text.rpartition("!")
        if not mark:
            return self.cells(text, sheet, home)
        if "[" in prefix and not re.match(r"^'?[^']*\[[^\]]*\][^\[\]]*'?$", prefix):
            return text
        return self.prefix(prefix) + "!" + self.cells(cells, prefix.strip("'").replace("''", "'"), home)

    def formula(self, text, sheet, home=None):
        """HOME is the cell of the formula, or None when it is not in a cell."""
        tokens = Tokenizer(text if text.startswith("=") else "=" + text)
        return "".join(
            self.reference(token.value, sheet, home) if token.subtype == "RANGE" else token.value for token in tokens.items
        )

    def link(self, text):
        prefix, mark, cells = text.rpartition("!")
        return self.prefix(prefix) + mark + cells if mark else text

    def areas(self, text, sheet):
        """A list of areas with spaces between them."""
        areas = [self.cells(area, sheet) for area in str(text).split()]
        return sorted(one_area(area) for area in areas if area != "#REF!")

    def rule_areas(self, text, sheet):
        return self.areas(text, sheet)

    def table(self, name, area, sheet):
        return self.areas(area, sheet)

    def is_blank(self, name, table, sheet):
        """Whether the only row of the table is the place of its first record."""
        return bool(table.insertRow)

    def place(self, row, column, sheet):
        """Where the cell is afterwards, or None."""
        if not self.is_moved(sheet):
            return row, column
        if self.axis == "rows":
            moved = self.interval(row, row)
            return moved and (moved[0], column)
        moved = self.interval(column, column)
        return moved and (row, moved[0])


class Move(Same):
    """Rows or columns of one sheet are added before a place, or removed from it."""

    number = 2

    def __init__(self, kind, sheet, place):
        self.axis = "rows" if kind.startswith("rows") else "columns"
        self.adds = kind.endswith("Added")
        self.sheet = sheet
        self.at = int(place)

    def is_moved(self, sheet):
        return sheet is not None and sheet.lower() == self.sheet.lower()

    def is_blank(self, name, table, sheet):
        _, top, _, bottom = range_boundaries(table.ref)
        is_split = self.is_moved(sheet) and self.axis == "rows" and self.adds and top < self.at <= bottom
        return not is_split and super().is_blank(name, table, sheet)

    def interval(self, first, last):
        limit, number, at = LIMITS[self.axis], self.number, self.at
        if first == 1 and last == limit:
            return first, last
        if self.adds:
            first, last = first + number * (first >= at), last + number * (last >= at)
            return (first, min(last, limit)) if first <= limit else None
        after = at + number
        new_first = first if first < at else max(first - number, at)
        new_last = last if last < at else (last - number if last >= after else at - 1)
        if last == limit:
            new_last = limit
        return (new_first, new_last) if new_first <= new_last else None


class Rename(Same):
    def __init__(self, sheet, name):
        self.sheet, self.name = sheet, name

    def title(self, name):
        return self.name if name.lower() == self.sheet.lower() else name


class Reorder(Same):
    def __init__(self, sheet, place):
        self.sheet, self.at = sheet, int(place)

    def order(self, names):
        names = [name for name in names if name != self.sheet]
        names.insert(self.at - 1, self.sheet)
        return names


class Growth(Move):
    """A table gets one row after its last one. Whole rows are added when the cells below are not free.
    The first record of a table without data goes to its blank row."""

    number, adds, axis = 1, True, "rows"

    def __init__(self, sheet, name, book):
        self.sheet, self.name = sheet, name
        page = book[sheet]
        table = page.tables[name]
        self.left, top, self.right, bottom = range_boundaries(table.ref)
        self.totals = table.totalsRowCount or 0
        self.last = bottom - self.totals
        self.firsts = {top, top + (1 if table.headerRowCount is None else table.headerRowCount)}
        row = [page._cells.get((self.last, column)) for column in range(self.left, self.right + 1)]
        self.fills = bool(table.insertRow) and max(self.firsts) == self.last and all(cell is None or cell.value is None for cell in row)
        self.at = self.last + (0 if self.fills else 1)
        self.inserts = not self.fills and (bool(self.totals) or self.is_used(page))

    def is_used(self, page):
        for column in range(self.left, self.right + 1):
            cell = page._cells.get((self.at, column))
            if cell is not None and cell.value is not None:
                return True
        areas = [str(area) for area in page.merged_cells.ranges]
        areas += [table.ref for name, table in dict.items(page.tables)]
        areas += [cell.value.ref for cell in page._cells.values() if isinstance(cell.value, ArrayFormula)]
        areas += [page.auto_filter.ref] if page.auto_filter.ref else []
        for area in areas:
            left, top, right, bottom = range_boundaries(area)
            if top <= self.at <= bottom and left <= self.right and self.left <= right:
                return True
        return False

    def interval(self, first, last):
        return super().interval(first, last) if self.inserts else (first, last)

    def covers(self, text):
        corners = [CORNER.match(part) for part in text.split(":")]
        if not all(match and match[2] and match[4] for match in corners):
            return False
        left, top, right, bottom = range_boundaries(text.replace("$", ""))
        return not self.fills and bottom == self.last and top in self.firsts and self.left <= left and right <= self.right

    def grown(self, text):
        first, _, last = text.partition(":")
        match = CORNER.match(last or first)
        return first + ":" + corner_with(match, "rows", int(match[4]) + 1)

    def cells(self, text, sheet, home=None):
        if self.is_moved(sheet) and ":" in text and self.covers(text):
            is_inside = home and home[0].lower() == self.sheet.lower() and self.is_data(*home[1:])
            is_free = home is None or is_inside
            if not is_free or text.count("$") == 4:
                return self.grown(text)
        return super().cells(text, sheet, home)

    def is_data(self, row, column):
        return max(self.firsts) <= row <= self.last and self.left <= column <= self.right

    def areas(self, text, sheet):
        return self.areas_growing(text, sheet, lambda area: ":" in area)

    def rule_areas(self, text, sheet):
        return self.areas_growing(text, sheet, lambda area: True)

    def areas_growing(self, text, sheet, may_grow):
        areas = []
        for area in str(text).split():
            if self.is_moved(sheet) and may_grow(area) and self.covers(area):
                areas.append(self.grown(area))
            else:
                areas.append(Move.cells(self, area, sheet) if self.inserts else area)
        return sorted(one_area(area) for area in areas)

    def table(self, name, area, sheet):
        if sheet == self.sheet and name == self.name:
            left, top, right, bottom = range_boundaries(area)
            return [f"{get_column_letter(left)}{top}:{get_column_letter(right)}{bottom + (0 if self.fills else 1)}"]
        return self.areas(area, sheet)

    def is_blank(self, name, table, sheet):
        if (sheet, name) == (self.sheet, self.name):
            return False
        return super().is_blank(name, table, sheet) if self.inserts else bool(table.insertRow)


def number_of(text):
    """The number of a row or a column in a corner, or None."""
    if text is None:
        return None
    return int(text) if text.isdigit() else column_index_from_string(text.upper())


def corner_with(match, axis, number):
    letters, digits = match[2] or "", match[4] or ""
    if axis == "rows":
        digits = str(number)
    else:
        letters = get_column_letter(number)
    return f"{match[1]}{letters}{match[3]}{digits}"


def one_area(area):
    """B2 for B2:B2."""
    first, _, last = area.partition(":")
    return first if first == last else area


def content(cell, move, sheet):
    value = cell.value
    home = (sheet, cell.row, cell.column)
    if isinstance(value, ArrayFormula):
        return "array", move.areas(value.ref, sheet), move.formula(value.text or "=", sheet, home)
    if isinstance(value, DataTableFormula):
        inputs = [move.areas(each, sheet) for each in (value.r1, value.r2) if each]
        return "data table", move.areas(value.ref, sheet), inputs
    if cell.data_type == "f":
        return "formula", move.formula(value, sheet, home)
    return type(value).__name__, value


def rule_formulas(formulas, sqref, move, sheet):
    """The formulas are written for the first cell of the areas. When it goes, they are written for the next one."""
    boxes = [range_boundaries(area) for area in str(sqref).split()]
    base = min(box[1] or 1 for box in boxes), min(box[0] or 1 for box in boxes)
    left = [moved for area in str(sqref).split() for moved in kept(area, move, sheet)]
    first = min(place[0] for place in left), min(place[1] for place in left)
    old = address(*base)
    found = []
    for text in formulas:
        if not text:
            continue
        if first != base:
            text = Translator("=" + str(text), origin=old).translate_formula(address(*first))
        found.append(move.formula(str(text), sheet).lstrip("="))
    return found


def kept(area, move, sheet):
    """The first cell of the area that stays, with its old address."""
    left, top, right, bottom = [each or limit for each, limit in zip(range_boundaries(area), (1, 1, 16384, 1048576))]
    rows = range(top, min(bottom, top + 2) + 1)
    columns = range(left, min(right, left + 2) + 1)
    for row in rows:
        for column in columns:
            if move.place(row, column, sheet):
                yield row, column
                return


def address(row, column):
    return f"{get_column_letter(column)}{row}"


def widths(sheet, move):
    """The runs of columns with the same width, state and group."""
    name, runs = sheet.title, []
    for each in sorted(sheet.column_dimensions.values(), key=lambda each: each.min or 0):
        if not each.min:
            continue
        ends = each.min, each.max
        if move.is_moved(name) and move.axis == "columns":
            ends = move.interval(*ends)
        if ends is None:
            continue
        look = (each.width if each.customWidth else None, each.hidden, each.outlineLevel, each.collapsed)
        if look == (None, False, 0, False):
            continue
        if runs and runs[-1][2] == look and runs[-1][1] + 1 == ends[0]:
            runs[-1] = runs[-1][0], ends[1], look
        else:
            runs.append((*ends, look))
    return runs


def frozen(sheet, move):
    """How many rows and columns are frozen. The rows that are above them cannot be known when the sheet is scrolled."""
    view = sheet.sheet_view
    pane = view.pane
    if pane is None or pane.state not in ("frozen", "frozenSplit") or view.topLeftCell not in (None, "A1"):
        return None
    counts = {"rows": int(pane.ySplit or 0), "columns": int(pane.xSplit or 0)}
    if move.is_moved(sheet.title) and counts[move.axis]:
        ends = move.interval(1, counts[move.axis])
        counts[move.axis] = ends[1] if ends else 0
    return (counts["rows"], counts["columns"]) if any(counts.values()) else None


def describe(book, results, move):
    """All that openpyxl knows of the workbook and that says where something is. The
    set has the cells that it does not read as they are: it gives a style of its
    own to the cells inside a merged area, and does not say that a cell holds a
    result of an array formula."""
    found, uncertain = {}, set()
    found["order", None] = move.order([move.title(name) if move.title(name) != name else name for name in book.sheetnames])
    found["active", None] = move.title(book.active.title) if book.active else None
    for sheet in book.worksheets:
        name = sheet.title
        title = move.title(name)
        found["state", title] = sheet.sheet_state
        for (row, column), cell in sheet._cells.items():
            place = move.place(row, column, name)
            if place is None:
                continue
            if isinstance(cell, MergedCell):
                uncertain.add(("cell", title, place))
            if isinstance(cell.value, ArrayFormula):
                left, top, right, bottom = range_boundaries(cell.value.ref)
                uncertain.update(
                    ("cell", title, move.place(line, each, name))
                    for line in range(top, bottom + 1)
                    for each in range(left, right + 1)
                    if (line, each) != (row, column)
                )
            if cell.value is not None or cell.has_style:
                found["cell", title, place] = (
                    content(cell, move, name),
                    cell.number_format,
                    cell.font.name,
                    cell.font.b,
                    cell.fill.fgColor.rgb if isinstance(cell.fill.fgColor.rgb, str) else None,
                )
            if cell.comment:
                found["comment", title, place] = cell.comment.text
            if cell.hyperlink:
                location = cell.hyperlink.location
                found["link", title, place] = cell.hyperlink.target or (location and move.link(location))
        for row, dimension in sheet.row_dimensions.items():
            place = move.place(row, 1, name) if move.axis == "rows" else (row, 1)
            if place and dimension.height is not None:
                found["height", title, place[0]] = dimension.height
        found["widths", title] = widths(sheet, move)
        found["frozen", title] = frozen(sheet, move)
        merged = [move.areas(area, name) for area in sheet.merged_cells.ranges]
        found["merged", title] = sorted(area[0] for area in merged if area and ":" in area[0])
        found["rules", title] = sorted(
            (move.rule_areas(rule.sqref, name), [rule_formulas(each.formula, rule.sqref, move, name) for each in rule.rules])
            for rule in sheet.conditional_formatting
            if move.areas(rule.sqref, name)
        )
        found["validations", title] = sorted(
            (move.rule_areas(each.sqref, name), rule_formulas([each.formula1, each.formula2], each.sqref, move, name))
            for each in sheet.data_validations.dataValidation
            if move.areas(each.sqref, name)
        )
        found["filter", title] = move.areas(sheet.auto_filter.ref or "", name)
        found["tables", title] = sorted((key, move.table(key, table.ref, name), move.is_blank(key, table, name)) for key, table in dict.items(sheet.tables))
        for key, each in sheet.defined_names.items():
            found["name", title, key] = move.formula(each.value or "", None)
        found["print area", title] = move.formula(sheet.print_area, None) if sheet.print_area else ""
        found["print titles", title] = move.formula(sheet.print_titles, None) if sheet.print_titles else ""
    for key, each in book.defined_names.items():
        found["name", None, key] = move.formula(each.value or "", None)
    for sheet in results.worksheets:
        for (row, column), cell in sheet._cells.items():
            place = move.place(row, column, sheet.title)
            if place and cell.value is not None:
                found["result", move.title(sheet.title), place] = cell.value
    return found, uncertain


def members(path):
    with zipfile.ZipFile(path) as archive:
        return {name.replace("\\", "/"): read(archive, name) for name in archive.namelist()}


def read(archive, name):
    try:
        return archive.read(name)
    except zipfile.BadZipFile:
        return b"damaged"


def targets(parts):
    """The relations of a package: each part with those that it leads to, by their numbers."""
    found = {}
    for name, data in parts.items():
        folder, _, base = name.rpartition("_rels/")
        if not base.endswith(".rels") or data == b"damaged":
            continue
        source = folder + base[: -len(".rels")]
        for each in ElementTree.fromstring(data):
            if each.get("TargetMode", "Internal").lower() == "internal":
                target = unquote(each.get("Target", "").partition("#")[0])
                path = posixpath.normpath(posixpath.join("/" + folder, target))
                found.setdefault(source.lower(), {})[each.get("Id")] = path.lstrip("/").lower()
    return found


def chart_formulas(parts, move):
    found = []
    for name in sorted(parts):
        if re.search(r"/charts/chart[^/]*\.xml$", name):
            for text in re.findall(rb"<(?:\w+:)?f>([^<]*)</", parts[name]):
                text = text.decode().replace("&apos;", "'").replace("&quot;", '"').replace("&lt;", "<")
                found.append((name, move.formula(text.replace("&gt;", ">").replace("&amp;", "&"), None)))
    return found


def drawings(parts, relations, move):
    """The places of the drawings and of the notes of each sheet."""
    books = [name for name in relations.get("", {}).values() if re.search(r"workbook\d*\.xml$", name)]
    names = {name.lower(): name for name in parts}
    found = {}
    for book in books:
        for sheet in ElementTree.fromstring(parts[names[book]]).iter(SPREADSHEET + "sheet"):
            page = relations.get(book, {}).get(sheet.get(RELATION))
            for part in relations.get(page, {}).values():
                if part not in names or "/drawings/" not in part:
                    continue
                title = sheet.get("name")
                if part.endswith(".xml"):
                    found["drawing", move.title(title), part] = anchors(parts[names[part]], move, title)
                elif part.endswith(".vml"):
                    found["note", move.title(title), part] = notes(parts[names[part]], move, title)
    return found


def anchors(data, move, sheet):
    found = []
    for anchor in ElementTree.fromstring(data):
        kind = anchor.tag.rpartition("}")[2]
        if kind not in ("oneCellAnchor", "twoCellAnchor"):
            continue
        moves = "oneCell" if kind == "oneCellAnchor" else anchor.get("editAs", "twoCell")
        places = {}
        for each in anchor:
            end = each.tag.rpartition("}")[2]
            if end in ("from", "to"):
                places[end] = {part.tag.rpartition("}")[2]: int(part.text) for part in each}
        start = places["from"]
        if moves == "absolute":
            found.append((moves, sorted(start.items())))
            continue
        if moves == "oneCell" or "to" not in places:
            found.append((moves, start_of(start, move, sheet)))
            continue
        found.append((moves, *ends_of(start, places["to"], move, sheet)))
    return found


def start_of(start, move, sheet):
    place = dict(start)
    if move.is_moved(sheet):
        word, offset = ("row", "rowOff") if move.axis == "rows" else ("col", "colOff")
        moved = move.interval(start[word] + 1, start[word] + 1)
        place[word] = moved[0] - 1 if moved else move.at - 1
        place[offset] = start[offset] if moved else 0
    return sorted(place.items())


def ends_of(start, stop, move, sheet):
    """A drawing that ends at the start of a cell does not cover this cell. One whose cells all go keeps its size."""
    end = dict(stop)
    if move.is_moved(sheet):
        word, offset = ("row", "rowOff") if move.axis == "rows" else ("col", "colOff")
        is_inside = stop[offset] > 0 or stop[word] == start[word]
        last = stop[word] + 1 if is_inside else stop[word]
        moved = move.interval(last, last)
        if move.interval(start[word] + 1, last) is None:
            end[word] = move.at - 1 + stop[word] - start[word]
        elif moved:
            end[word] = moved[0] - 1 if is_inside else moved[0]
        else:
            end[word], end[offset] = move.at - 1, 0
    return start_of(start, move, sheet), sorted(end.items())


def notes(data, move, sheet):
    """The cells of the notes. The old format of drawings is not always XML."""
    found = []
    for shape in re.findall(rb"<x:ClientData ObjectType=\"Note\".*?</x:ClientData>", data, re.DOTALL):
        row, column = re.search(rb"<x:Row>(\d+)<", shape), re.search(rb"<x:Column>(\d+)<", shape)
        if row and column:
            found.append(move.place(int(row[1]) + 1, int(column[1]) + 1, sheet))
    return sorted(place for place in found if place)


def load(path):
    return openpyxl.load_workbook(path), openpyxl.load_workbook(path, data_only=True)


def check_archives(old, new, move):
    for name, data in old.items():
        if name not in new:
            if not name.lower().endswith("calcchain.xml"):
                yield f"the part {name} is lost"
        elif new[name] != data and not MAY_CHANGE.search("/" + name):
            yield f"the part {name} changed"
    for name in new.keys() - old.keys():
        yield f"the part {name} is new"
    try:
        before, after = targets(old), targets(new)
    except ElementTree.ParseError as error:
        yield f"relations that cannot be read: {error}"
        return
    for source in before.keys() | after.keys():
        one = {key: name for key, name in before.get(source, {}).items() if not name.endswith("calcchain.xml")}
        if "calcchain.xml" in str(after.get(source)):
            one = before.get(source)
        if one != after.get(source, {}):
            yield f"{source} leads to {after.get(source)} instead of {one}"
    for one, other in zip(chart_formulas(old, move), chart_formulas(new, Same())):
        if one != other:
            yield f"a chart has {other} instead of {one}"
    try:
        expected = drawings(old, before, move)
    except (ElementTree.ParseError, KeyError, ValueError):
        return
    found = drawings(new, after, Same())
    for key in sorted(expected.keys() | found.keys()):
        if expected.get(key) != found.get(key):
            yield told(key, found.get(key), expected.get(key))


def told(key, found, expected):
    """The difference, without what two lists have in common."""
    if isinstance(found, list) and isinstance(expected, list):
        found, expected = [x for x in found if x not in expected], [x for x in expected if x not in found]
    return f"{key}: {found!r} instead of {expected!r}"


def move_for(kind, sheet, place, book):
    if kind == "sheetRenamed":
        return Rename(sheet, place)
    if kind == "sheetMoved":
        return Reorder(sheet, place)
    if kind == "tableGrown":
        return Growth(sheet, place, book)
    return Move(kind, sheet, place)


def differences(before, copy, move):
    expected, uncertain = describe(*before, move)
    found, others = describe(*load(copy), Same())
    if isinstance(move, Growth):
        if found["cell", move.sheet, (move.at, move.left)][0] != ("str", "added"):
            yield "the new row has not the new value"
        uncertain.update(key for key in found if key[0] in ("cell", "result") and is_new(key, move))
    if isinstance(move, Move) and move.axis == "columns" and move.adds:
        # The new columns of a table have a name, which its first row shows.
        for _, areas, _ in found["tables", move.sheet]:
            left, top, right, _ = range_boundaries(areas[0])
            for column in range(max(left, move.at), min(right, move.at + move.number - 1) + 1):
                if str(found.get(("result", move.sheet, (top, column)), "")).startswith("Column"):
                    uncertain.update((kind, move.sheet, (top, column)) for kind in ("cell", "result"))
    if None in (expected["active", None], found["active", None]) and len(before[0].sheetnames) < number_of_sheets(copy):
        uncertain.add(("active", None))
    for key in sorted((expected.keys() | found.keys()) - uncertain - others, key=str):
        one, other = expected.get(key), found.get(key)
        if one != other and not (key[0] == "result" and other is None):
            yield told(key, other, one)


def number_of_sheets(path):
    """openpyxl leaves out the sheets without a part."""
    parts = members(path)
    return sum(len(re.findall(rb"<(?:\w+:)?sheet\s", data)) for name, data in parts.items() if name.endswith("workbook.xml"))


def is_new(key, move):
    row, column = key[2]
    return key[1] == move.sheet and row == move.at and move.left <= column <= move.right


def check(task):
    """What is wrong in the copies of one workbook."""
    original, edited, edits = task
    warnings.simplefilter("ignore")
    old = members(original)
    try:
        before = load(original)
    except Exception:
        before = None
    answers = []
    for kind, sheet, place in edits:
        copy = edited / kind / original.name
        is_read = before is not None and sheet in before[0].sheetnames
        try:
            if is_read or kind != "tableGrown":
                move = move_for(kind, sheet, place, before and before[0])
                problems = list(check_archives(old, members(copy), move))
            if is_read:
                problems += differences(before, copy, move)
        except Exception as error:
            problems = [f"{type(error).__name__}: {error}"]
        answers.append((kind, "compared" if is_read else "not read by openpyxl", problems))
    return original.name, answers


def main():
    originals, edited = map(Path, sys.argv[1:3])
    counts, tasks = Counter(), {}
    for line in (edited / "operations.tsv").read_text(encoding="utf-8").splitlines():
        name, kind, status, sheet, place = line.split("\t")
        if kind in KINDS:
            counts[kind, status] += 1
            if status == "OK":
                tasks.setdefault(name, []).append((kind, sheet, place))
    tasks = [(originals / name, edited, edits) for name, edits in tasks.items()]
    tasks.sort(key=lambda task: -task[0].stat().st_size)
    wrong = 0
    with Pool(3) as pool:
        for name, answers in pool.imap_unordered(check, tasks):
            for kind, status, problems in answers:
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
