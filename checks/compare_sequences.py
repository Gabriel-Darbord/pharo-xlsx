"""Compare workbooks after ten random edits with what the model of workbook_model.py predicts.

    python -I compare_sequences.py SEQUENCES EDITED [DUMPS...]

random_edits.py wrote SEQUENCES, and XLSXSequenceCheck wrote EDITED. The script reads the XML of
each edited workbook itself. It expects:

- the edits that the model refuses to be refused, and no other;
- the same sheets, names, cells, formulas, styles, results, tables, rules, links, comments, charts
  and places of drawings as in the model;
- the same bytes in each part whose content did not change.

DUMPS are folders with what openpyxl and Apache POI read in the edited workbooks, which has to be the same.
"""

import json
import re
import struct
import sys
import zipfile
from collections import Counter
from multiprocessing import Pool
from pathlib import Path

from lxml import etree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from random_edits import FORMATS, link_to, sequence, start_of  # noqa: E402
from workbook_model import COLUMNS, Sheet, letters, quoted  # noqa: E402

PARSER = etree.XMLParser(resolve_entities=False, no_network=True)
RELATION = "{http://schemas.openxmlformats.org/officeDocument/2006/relationships}id"
# A text, the name of a sheet with quotes, or one without.
WORD = re.compile(r"\"(?:[^\"]|\"\")*\"|'(?:[^']|'')+'!|[^\s\"'!(),+\-*/&<>=^;{}]+!")
CELL = re.compile(r"(\$?)([A-Z]{1,3})(\$?)(\d+)")
PREFIX = re.compile(r"'(?:[^']|'')+'!")
ESCAPED = re.compile(r"\\x([0-9a-f]{4})")
LOOKS_LIKE_A_CELL = re.compile(r"[A-Z]{1,3}\d+|R\d*(C\d*)?|C\d*|TRUE|FALSE", re.IGNORECASE)


def column_number(text):
    number = 0
    for each in text:
        number = number * 26 + ord(each) - 64
    return number


def words(text, change):
    """The text with each piece changed. The change gets a piece, and whether it is a text or the name of a sheet."""
    pieces, end = [], 0
    for match in WORD.finditer(text):
        pieces += [change(text[end : match.start()], False), change(match[0], True)]
        end = match.end()
    return "".join(pieces) + change(text[end:], False)


def normal(text):
    """The formula with quotes around all names of sheets. A name that needs them and has none is wrong."""

    def change(piece, is_word):
        if not is_word or piece[0] in "\"'":
            return piece
        name = piece[:-1]
        for each in re.sub(r"^\[\d+\]", "", name).split(":"):
            if not re.fullmatch(r"[^\W\d][\w.]*", each) or LOOKS_LIKE_A_CELL.fullmatch(each):
                return f"<{name} without quotes>!"
        return piece if name[0] == "[" else quoted(name) + "!"

    return words(text, change)


def shifted(text, down, right):
    """The text of a shared formula for another cell."""

    def cell(match):
        column = match[2] if match[1] else letters(column_number(match[2]) + right)
        return f"{match[1]}{column}{match[3]}{match[4] if match[3] else int(match[4]) + down}"

    return words(text, lambda piece, is_word: piece if is_word else CELL.sub(cell, piece))


def address(text):
    match = CELL.fullmatch(text)
    return int(match[4]), column_number(match[2])


def box(area):
    first, _, last = area.partition(":")
    (top, left), (bottom, right) = address(first), address(last or first)
    return top, bottom, left, right


# What the model says


def expected(book):
    """The facts of the workbook, by kind and place. The results are apart: see check_results."""
    facts = {
        "sheets": [(each.name, each.state) for each in book.sheets],
        "active": book.active.name,
        "first tab": book.first_tab.name,
        "names": sorted((each.name, each.sheet.name if each.sheet else "", each.formula.text(book)) for each in book.names),
    }
    for sheet in book.sheets:
        for kind, fact in expected_sheet(book, sheet).items():
            facts[kind, sheet.name] = fact
    return facts


def expected_sheet(book, sheet):
    cells, arrays = {}, {}
    for key, cell in sheet.cells.items():
        row, column = sheet.place(key)
        where = f"{letters(column)}{row}"
        if cell.array:
            arrays[where] = cell.array.text()
        if cell.formula:
            cells[where] = "=" + cell.formula.text(book), cell.style
        elif cell.value is not None or cell.style:
            cells[where] = cell.value, cell.style
    for area in arrays.values():
        for each in inside(area)[1:]:
            cells[each] = "in an array", cells[each][1] if each in cells else 0
    widths = {}
    for area, attributes in sheet.widths:
        first, last = area.places("columns")
        widths.update({column: normal_width(attributes) for column in range(first, min(last, COLUMNS) + 1)})
    tables = []
    for table in sheet.tables:
        top, bottom, left, right = table.area.box()
        columns = []
        for each in table.columns:
            # The table says the formula of its totals again.
            total = sheet.at(bottom, sheet.columns.place(each.identity)).formula.text(book) if each.total == "custom" else None
            columns.append((each.name, each.formula and each.formula.text(book), each.total, total))
        filtered = f"{letters(left)}{top}:{letters(right)}{bottom - table.has_totals}"
        tables.append((table.name, table.area.text(), filtered, table.has_totals, table.is_blank, columns))
    start = sheet.filter and sheet.filter.places("columns")[0]
    comments = {f"{letters(sheet.columns.place(key[1]))}{sheet.rows.place(key[0])}": text for key, text in sheet.comments.items()}
    return {
        "cells": cells,
        "arrays": arrays,
        "widths": widths,
        "heights": {sheet.rows.place(key): normal_width(each) for key, each in sheet.heights.items()},
        "frozen": tuple(sheet.frozen),
        "selected": sheet is book.active,
        "merged": sorted(area.text() for area in sheet.merged),
        "filter": (sheet.filter.text(), sorted(sheet.columns.place(each) - start for each in sheet.filtered)) if sheet.filter else None,
        "rules": sorted((rule.kind, " ".join(area.text() for area in rule.areas), rule.formula.text(book)) for rule in sheet.rules),
        "links": sorted((area.text(), link_to(target) if isinstance(target, Sheet) else target) for area, target in sheet.links),
        "comments": comments,
        "shapes of comments": sorted(comments),
        "tables": tables,
        "drawings": [(*map(end_of, (each.start, each.stop)), each.moves) for each in sheet.drawings],
        "charts": [[formula.text(book) for formula in each.chart] for each in sheet.drawings if each.chart],
    }


def end_of(end):
    (column, right), (row, down) = end
    return column, right, row, down


def normal_width(attributes):
    return {key: float(attributes[key]) for key in ("width", "ht", "hidden", "outlineLevel", "style") if float(attributes.get(key, 0))}


def inside(area):
    top, bottom, left, right = box(area)
    return [f"{letters(column)}{row}" for row in range(top, bottom + 1) for column in range(left, right + 1)]


# What the file says


class File:
    def __init__(self, path):
        with zipfile.ZipFile(path) as archive:
            self.parts = {name: archive.read(name) for name in archive.namelist()}
        self.strings = ["".join(each.itertext("{*}t")) for each in self.root("xl/sharedStrings.xml").iter("{*}si")]
        self.results, self.sheet_parts, self.asks = {}, {}, False
        self.facts = self.read()

    def root(self, name):
        return etree.fromstring(self.parts[name], PARSER)

    def related(self, name):
        """The relations of a part: each identifier with its kind and its target."""
        folder, _, base = name.rpartition("/")
        relations = f"{folder}/_rels/{base}.rels"
        if relations not in self.parts:
            return {}
        found = {}
        for each in self.root(relations):
            target = each.get("Target")
            if each.get("TargetMode") != "External":
                target = target[1:] if target[0] == "/" else self.path(folder, target)
            found[each.get("Id")] = each.get("Type").rpartition("/")[2], target
        return found

    @staticmethod
    def path(folder, target):
        parts = folder.split("/")
        for each in target.split("/"):
            parts = parts[:-1] if each == ".." else [*parts, each]
        return "/".join(parts)

    def read(self):
        root, relations = self.root("xl/workbook.xml"), self.related("xl/workbook.xml")
        sheets = list(root.iter("{*}sheet"))
        names = [each.get("name") for each in sheets]
        view = next(root.iter("{*}workbookView"))
        calculation = root.find("{*}calcPr")
        self.asks = calculation is not None and calculation.get("fullCalcOnLoad") == "1"
        facts = {
            "sheets": [(each.get("name"), each.get("state", "visible")) for each in sheets],
            "active": names[int(view.get("activeTab", 0))],
            "first tab": names[int(view.get("firstSheet", 0))],
            "names": sorted(
                (each.get("name"), names[int(each.get("localSheetId"))] if each.get("localSheetId") else "", normal(each.text))
                for each in root.iter("{*}definedName")
            ),
        }
        for each in sheets:
            part = relations[each.get(RELATION)][1]
            self.sheet_parts[each.get("name")] = part
            for kind, fact in self.read_sheet(part, each.get("name")).items():
                facts[kind, each.get("name")] = fact
        if not any(facts["selected", name] for name in names):  # As when the selected sheet goes. The open tab is selected then.
            facts["selected", facts["active"]] = True
        return facts

    def read_sheet(self, part, name):
        root, relations = self.root(part), self.related(part)
        cells, arrays, heights, masters = {}, {}, {}, {}
        for row in root.iter("{*}row"):
            height = normal_width(row.attrib)
            if height:
                heights[int(row.get("r"))] = height
            for cell in row:
                self.read_cell(cell, name, cells, arrays, masters)
        for area in arrays.values():
            for each in inside(area)[1:]:
                if each in cells:
                    value, style = cells[each]
                    self.results[name, each] = value
                cells[each] = "in an array", cells[each][1] if each in cells else 0
        widths = {}
        for each in root.iter("{*}col"):
            for column in range(int(each.get("min")), min(int(each.get("max")), COLUMNS) + 1):
                widths[column] = normal_width(each.attrib)
        view = next(root.iter("{*}sheetView"), None)
        pane = None if view is None else view.find("{*}pane")
        frozen = (0, 0) if pane is None else (int(pane.get("xSplit", 0)), int(pane.get("ySplit", 0)))
        if pane is not None:
            row, column = address(pane.get("topLeftCell"))
            corner = {(True, True): "bottomRight", (True, False): "topRight", (False, True): "bottomLeft"}.get((frozen[0] > 0, frozen[1] > 0))
            if column <= frozen[0] or row <= frozen[1] or pane.get("activePane", "topLeft") != corner:
                frozen = "a pane that starts at " + pane.get("topLeftCell")
        found = root.find("{*}autoFilter")
        rules = [
            ("conditionalFormatting", each.get("sqref"), normal(next(each.iter("{*}formula")).text)) for each in root.iter("{*}conditionalFormatting")
        ]
        rules += [("dataValidation", each.get("sqref"), normal(each.findtext("{*}formula1"))) for each in root.iter("{*}dataValidation")]
        links = [
            (each.get("ref"), normal(each.get("location")) if each.get("location") else relations[each.get(RELATION)][1])
            for each in root.iter("{*}hyperlink")
        ]
        facts = {
            "cells": cells,
            "arrays": arrays,
            "widths": {column: each for column, each in widths.items() if each},
            "heights": heights,
            "frozen": frozen,
            "selected": view is not None and view.get("tabSelected") == "1",
            "merged": sorted(each.get("ref") for each in root.iter("{*}mergeCell")),
            "filter": None if found is None else (found.get("ref"), sorted(int(each.get("colId")) for each in found.iter("{*}filterColumn"))),
            "rules": sorted(rules),
            "links": sorted(links),
            "comments": {},
            "shapes of comments": [],
            "tables": [],
            "drawings": [],
            "charts": [],
        }
        for kind, target in relations.values():
            if kind == "comments":
                facts["comments"] = {each.get("ref"): "".join(each.itertext("{*}t")) for each in self.root(target).iter("{*}comment")}
            elif kind == "vmlDrawing":
                notes = self.root(target).iter("{*}ClientData")
                facts["shapes of comments"] = sorted(
                    f"{letters(int(each.findtext('{*}Column')) + 1)}{int(each.findtext('{*}Row')) + 1}" for each in notes
                )
            elif kind == "table":
                facts["tables"].append(self.read_table(target))
            elif kind == "drawing":
                self.read_drawings(target, facts)
        return facts

    def read_cell(self, cell, sheet, cells, arrays, masters):
        where, style = cell.get("r"), int(cell.get("s", 0))
        formula, value = cell.find("{*}f"), cell.findtext("{*}v")
        if value is not None:
            kind = cell.get("t", "n")
            value = self.strings[int(value)] if kind == "s" else float(value) if kind == "n" else value
        elif cell.get("t") == "inlineStr":
            value = "".join(cell.itertext("{*}t"))
        if formula is None:
            if value is not None or style:
                cells[where] = value, style
            return
        if value is not None:
            self.results[sheet, where] = value
        text = formula.text or ""
        if formula.get("t") == "array":
            arrays[where] = formula.get("ref")
        elif formula.get("t") == "shared":
            if text:
                masters[formula.get("si")] = where, text
            else:
                first, text = masters[formula.get("si")]
                (row, column), (top, left) = address(where), address(first)
                text = shifted(text, row - top, column - left)
        cells[where] = "=" + normal(text), style

    def read_table(self, part):
        root = self.root(part)
        columns = []
        for each in root.iter("{*}tableColumn"):
            formula, total = (each.findtext("{*}" + name) for name in ("calculatedColumnFormula", "totalsRowFormula"))
            columns.append((each.get("name"), formula and normal(formula), each.get("totalsRowFunction"), total and normal(total)))
        numbers = [each.get("id") for each in root.iter("{*}tableColumn")]
        if len(set(numbers)) < len(numbers) or int(root.find("{*}tableColumns").get("count")) != len(numbers):
            columns.append("wrong numbers of columns")
        filtered = root.find("{*}autoFilter").get("ref")
        return root.get("name"), root.get("ref"), filtered, root.get("totalsRowCount") == "1", root.get("insertRow") == "1", columns

    def read_drawings(self, part, facts):
        relations = self.related(part)
        for anchor in self.root(part):
            ends = [[int(each.text) for each in anchor.find("{*}" + end)] for end in ("from", "to")]
            facts["drawings"].append((*((column + 1, right, row + 1, down) for column, right, row, down in ends), anchor.get("editAs", "twoCell")))
            for chart in anchor.iter("{http://schemas.openxmlformats.org/drawingml/2006/chart}chart"):
                root = self.root(relations[chart.get(RELATION)][1])
                facts["charts"].append([normal(each.text) for each in root.iter("{*}f")])


# The comparison


def check_facts(wanted, found):
    for key in sorted(wanted.keys() | found.keys(), key=str):
        one, other = wanted.get(key), found.get(key)
        if one == other:
            continue
        if isinstance(one, dict) and isinstance(other, dict):
            for each in sorted(one.keys() | other.keys(), key=str):
                if one.get(each) != other.get(each):
                    yield f"{key} {each}: {other.get(each)!r} instead of {one.get(each)!r}"
        else:
            yield f"{key}: {other!r} instead of {one!r}"


def check_results(book, file):
    """A result goes when a cell that the formula uses changes. When only the library is not sure, it may go."""
    missing = False
    for sheet, key, cell in book.cell_formulas():
        row, column = sheet.place(key)
        where = f"{letters(column)}{row}"
        found = file.results.get((sheet.name, where))
        missing = missing or found is None
        places = inside(cell.array.text()) if cell.array else [where]
        results = [file.results.get((sheet.name, each)) for each in places]
        if cell.must_go and any(each is not None for each in results):
            yield f"{sheet.name} {where}: a result {found!r} that is no longer true"
        elif not cell.may_go and found is None:
            yield f"{sheet.name} {where}: the result {cell.result} is lost"
        elif found is not None and found != cell.result:
            yield f"{sheet.name} {where}: the result {found!r} instead of {cell.result}"
        elif any((each is None) != (found is None) for each in results):
            yield f"{sheet.name} {where}: a part of the results of an array"
    if missing and not file.asks:
        yield "a result is absent, and the file does not ask for a calculation"


def contents(book):
    """Each part of a file with what the model knows of it. A part with the same content has to have the same bytes."""
    found = {}
    for sheet in book.sheets:
        if sheet.number is None:
            continue
        facts = expected_sheet(book, sheet)
        found[f"xl/drawings/drawing{sheet.number}.xml"] = facts["drawings"]
        found[f"xl/comments{sheet.number}.xml"] = found[f"xl/drawings/vmlDrawing{sheet.number}.vml"] = facts["comments"]
        found[f"xl/tables/table{sheet.number}.xml"] = facts["tables"]
        rest = {key: fact for key, fact in facts.items() if key not in ("drawings", "charts", "tables", "comments", "shapes of comments")}
        found[f"xl/worksheets/sheet{sheet.number}.xml"] = rest
        found.update({f"xl/charts/chart{each.number}.xml": [part.text(book) for part in each.chart] for each in sheet.drawings if each.chart})
    return found


def check_parts(before, after, old, new, edits):
    """The parts that nothing touched, and those that go."""
    one, other = contents(before), contents(after)
    kinds = {edit["op"] for edit, answer in edits if answer is None}
    gone = {part for sheet in before.sheets if sheet.number not in {each.number for each in after.sheets} for part in parts_of(sheet)}
    gone -= {new.sheet_parts[each.name] for each in after.sheets if each.number is None}  # A new sheet may take a free name.
    free = {"xl/workbook.xml", "xl/sharedStrings.xml"}
    if kinds & {"addSheet", "removeSheet"}:
        free |= {"[Content_Types].xml", "xl/_rels/workbook.xml.rels"}
    # The library writes no quotes that a name does not need. This shows when a sheet gets its first name back.
    names = {edit["name"] for edit, answer in edits if answer is None and edit["op"] == "renameSheet"} & {sheet.name for sheet in before.sheets}
    for name, data in old.parts.items():
        if name in gone and name in new.parts:
            yield f"the part {name} is still there"
        if name in free or name in gone:
            continue
        if name not in new.parts:
            yield f"the part {name} is lost"
        elif name in one and one[name] != other.get(name):
            continue
        elif name.startswith("xl/worksheets/sheet") and has_lost_results(name, old, new):
            continue
        elif new.parts[name] != data and without_quotes(new.parts[name], names) != without_quotes(data, names):
            yield f"the part {name} changed"
    if "addSheet" not in kinds and new.parts.keys() - old.parts.keys():
        yield f"new parts: {new.parts.keys() - old.parts.keys()}"


def without_quotes(data, names):
    for name in names:
        data = data.replace(f"'{name}'!".encode(), f"{name}!".encode())
    return data


def parts_of(sheet):
    """The parts that only this sheet uses, with their relations."""
    names = [f"worksheets/sheet{sheet.number}.xml", f"drawings/drawing{sheet.number}.xml", f"drawings/vmlDrawing{sheet.number}.vml"]
    names += [f"comments{sheet.number}.xml", f"tables/table{sheet.number}.xml"]
    names += [f"charts/chart{each.number}.xml" if each.chart else f"media/image{each.number}.png" for each in sheet.drawings]
    for name in names:
        folder, _, base = name.rpartition("/")
        yield f"xl/{name}"
        yield f"xl/{folder}/_rels/{base}.rels"


def has_lost_results(part, old, new):
    counts = [sum(file.sheet_parts[sheet] == part for sheet, _ in file.results) for file in (old, new)]
    return counts[0] != counts[1]


def check_dump(path, book):
    """What another program reads: the sheets, the names, and the cells with their formats and formulas."""
    wanted, found, sheet = {}, {}, None
    for each in book.sheets:
        for where, (value, style) in expected_sheet(book, each)["cells"].items():
            if value not in (None, "in an array"):
                wanted[each.name, where] = value, FORMATS[style]
    shared = {
        (each.name, f"{letters(each.columns.place(key[1]))}{each.rows.place(key[0])}")
        for each, key, cell in book.cell_formulas()
        if cell.shared is not None
    }
    sheets, names = [], []
    for line in path.read_text(encoding="utf-8").splitlines():
        fields = [ESCAPED.sub(lambda match: chr(int(match[1], 16)), each) for each in line.split("\t")]
        if fields[0] == "E":
            yield f"{path.parent.name}: {line}"
        elif fields[0] == "N":
            names.append((fields[2], fields[1], normal(fields[3])))
        elif fields[0] == "S":
            sheet = fields[1]
            sheets.append((sheet, fields[2]))
        elif fields[0] == "M":
            merged = sorted(area.text() for area in book.sheet(sheet).merged) if any(each.name == sheet for each in book.sheets) else []
            if fields[1].split() != sorted(merged):
                yield f"{path.parent.name}: merged cells {fields[1]} of {sheet}"
        elif fields[0] == "C":
            kind, text, form, formula = fields[2:6]
            value = "=" + normal(formula[1:]) if formula else text
            if not formula and kind == "float":
                value = struct.unpack(">d", bytes.fromhex(text))[0]
            elif not formula and kind == "integer":
                value = float(text)
            elif not formula and kind in ("date", "time", "duration"):
                value = "a date"
            found[sheet, fields[1]] = value, form
    if sheets != [(each.name, each.state) for each in book.sheets]:
        yield f"{path.parent.name}: the sheets {sheets}"
    # openpyxl gives the areas to print in another way.
    model = [(each.name, each.sheet.name if each.sheet else "", each.formula.text(book)) for each in book.names]
    if sorted(each for each in names if each[0][0] != "_") != sorted(each for each in model if each[0][0] != "_"):
        yield f"{path.parent.name}: the names {names}"
    for key, (value, form) in wanted.items():
        other = found.pop(key, (None, None))
        if isinstance(value, float | int) and other[0] == "a date":
            value = "a date"
        if other[1] is not None:
            other = other[0], other[1].replace("GENERAL", "General")
        if key in shared and isinstance(value, str) and other == (PREFIX.sub("", value), form):
            continue  # POI loses the name of the sheet in a shared formula.
        sheet = book.sheet(key[0])
        if form == FORMATS[0] and other == (value, FORMATS[sheet.style_for_new(address(key[1])[1])]):
            continue  # POI gives the style of the column to a cell that names no style.
        if other != (value, form):
            yield f"{path.parent.name}: {key}: {other} instead of {(value, form)}"
    results = {(each.name, where) for each in book.sheets for where, cell in expected_sheet(book, each)["cells"].items() if cell[0] == "in an array"}
    # openpyxl gives the address of a link to its cells without a value.
    for each in book.sheets:
        for area, _ in each.links:
            results |= {(each.name, where) for where in inside(area.text())}
    for key in found.keys() - results:
        yield f"{path.parent.name}: {key}: {found[key]}, which should not be there"


def check(task):
    seed, original, edited, dumps = task
    number = int(original.stem)
    book, edits, wanted = sequence(seed, number)
    answers = json.loads(edited.with_suffix(".json").read_text(encoding="utf-8"))
    outcomes = Counter((edit["op"], "refused" if answer else "made") for edit, answer in zip(edits, wanted))
    if isinstance(answers, str):
        return number, outcomes, [answers]
    problems = list(book.wrong_columns())
    for index, (edit, one, other) in enumerate(zip(edits, wanted, answers), 1):
        if (one is None) != (other is None):
            shown = {key: value for key, value in edit.items() if key[0] != "_"}
            problems.append(f"edit {index}, {shown}: the library says {other!r}, and the model {one!r}")
    if problems:
        return number, outcomes, problems[:1]
    try:
        old, new = File(original), File(edited)
        before = start_of(seed, number)
        problems += [f"at the start: {each}" for each in check_facts(expected(before), old.facts)]
        problems += check_facts(expected(book), new.facts)
        problems += check_results(book, new)
        problems += check_parts(before, book, old, new, list(zip(edits, wanted)))
        for folder in dumps:
            problems += check_dump(folder / (edited.name + ".txt"), book)
    except Exception as error:
        problems.append(f"{type(error).__name__}: {error}")
    return number, outcomes, problems


def main():
    sequences, edited, *dumps = map(Path, sys.argv[1:])
    seed = int((sequences / "seed.txt").read_text())
    tasks = [(seed, path, edited / path.name, dumps) for path in sorted(sequences.glob("*.xls[xm]"), key=lambda each: int(each.stem))]
    outcomes, wrong = Counter(), 0
    with Pool(3) as pool:
        for number, counts, problems in pool.imap(check, tasks, chunksize=20):
            outcomes += counts
            if problems:
                wrong += 1
                print(f"{number}: {len(problems)} differences")
                for problem in problems[:5]:
                    print("   ", problem[:600])
    for (kind, outcome), count in sorted(outcomes.items()):
        print(kind, outcome, count)
    print(f"{len(tasks)} sequences, {wrong} with a problem")
    return 1 if wrong or not tasks else 0


if __name__ == "__main__":
    sys.exit(main())
