"""Make workbooks and edits at random, with the model of workbook_model.py.

    python -I random_edits.py FOLDER NUMBER [SEED [--simple]]

This writes the workbooks 1.xlsx to NUMBER.xlsx (or .xlsm, when they have macros), and beside each a
file such as 1.json with ten edits. XLSXSequenceCheck makes the edits, and compare_sequences.py
compares what comes out with the model. The same seed gives the same workbooks and edits.

With --simple, the workbooks have only what Apache POI can move too, and one edit each. The file edits.tsv
has the edits for PoiEdit.java, and compare_poi.py compares the two.
"""

import json
import sys
import zipfile
from copy import deepcopy
from pathlib import Path
from random import Random
from xml.sax.saxutils import escape, quoteattr

sys.path.insert(0, str(Path(__file__).resolve().parent))
from workbook_model import (  # noqa: E402
    Area, Book, Cell, Column, Drawing, Field, Formula, Name, Reference, Rule, Seen, Sheet, Table, letters,
)  # fmt: skip

NAMES = [
    "May", "June", "Data", "It's", "O'Neil's 'best' 1", "Q1 2026", "a-b", "A1", "R1C1", "TRUE", "Sales & more", "1st", "x.y",
    "\u00c9t\u00e9", "\u58f2\u4e0a", "\u041c\u0430\u0439", "\u0395\u03bb\u03bb\u03ac\u03b4\u03b1 1", "May!", "[no]".strip("[]"), "\U0001f600",
]  # fmt: skip
BAD_NAMES = ["'May", "a/b", "[1]", "ab" * 16, ""]
FORMATS = ["General", "0.00", "#,##0", "0%", "yyyy\\-mm\\-dd"]
NUMBER_OF_EDITS = 10
SIMPLE_EDITS = ("insertRows", "removeRows", "insertColumns", "removeColumns", "renameSheet", "moveSheet", "removeSheet")
SPREADSHEET = "http://schemas.openxmlformats.org/spreadsheetml/2006/main"
RELATIONS = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
DRAWING = "http://schemas.openxmlformats.org/drawingml/2006"
XML = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
PICTURE = bytes.fromhex(
    "89504e470d0a1a0a0000000d49484452000000010000000108060000001f15c4890000000d49444154789c6360000002000001e221bc330000000049454e44ae426082"
)


class Maker:
    """Make one workbook."""

    def __init__(self, random, is_simple=False):
        self.random, self.is_simple = random, is_simple
        self.book = Book()
        self.result = 5000

    def chance(self, percent):
        return self.random.randrange(100) < percent

    # References

    def reference(self, home, fixed=None):
        """A cell, an area, or whole rows or columns, of any sheet."""
        random = self.random
        sheet = home if home and self.chance(45) else random.choice(self.book.sheets)
        top, left = random.randint(1, 12), random.randint(1, 7)
        is_area = self.chance(45)
        bottom = random.randint(top, 16) if is_area else top
        right = random.randint(left, 9) if is_area else left
        area = Area.at(sheet, top, left, bottom, right)
        if is_area and not self.is_simple and self.chance(20):
            area.ends["rows" if self.chance(60) else "columns"] = None, None
        signs = [(self.chance(35), self.chance(35)) if fixed is None else (fixed, fixed) for _ in range(2)]
        return Reference(area, signs, [sheet] if sheet is not home or self.chance(15) or fixed else [], is_area)

    def area_reference(self, sheet, home, top, left, bottom, right, fixed=False):
        signs = [(fixed, fixed)] * 2
        return Reference(Area.at(sheet, top, left, bottom, right), signs, [sheet] if sheet is not home or fixed else [], True)

    def formula(self, home):
        random = self.random
        one = self.reference(home)
        kinds = ["sum", "sum", "sum", "text", "two"]
        if not self.is_simple:
            kinds += ["indirect", "row", "rows", "name", "name", "table", "table", "external", "several"]
        kind = random.choice(kinds)
        if kind == "text":
            name = random.choice(self.book.sheets).name.replace('"', "")
            return Formula("COUNTA(", one, f')&"{name}!A1 ""{name}""!$B$2:C3"')
        if kind == "two":
            return Formula("SUM(", one, ")-MAX(", self.reference(home), ")*2")
        if kind == "indirect":
            return Formula('SUM(INDIRECT("A5"),', one, ")")
        if kind == "row":
            top, left = random.randint(1, 12), random.randint(1, 6)
            sheet = random.choice(self.book.sheets)
            return Formula("ROW(", Reference(Area.at(sheet, top, left, top, left), [(False, False)] * 2, [sheet]), ")")
        if kind == "rows":
            return Formula("ROWS(", self.area_reference(home, home, 2, 1, random.randint(4, 14), 3), ")")
        # The name of the sheet hides the one of the workbook.
        names = {name.name: name for name in self.book.names if name.sheet is None and name.name[0] != "_"}
        names.update({name.name: name for name in self.book.names if name.sheet is home and name.name[0] != "_"})
        names = list(names.values())
        if kind == "name" and names:
            return Formula("SUM(", random.choice(names), ")")
        tables = [table for sheet in self.book.sheets for table in sheet.tables]
        if kind == "table" and tables:
            table = random.choice(tables)
            return Formula("SUM(", Field(table, random.choice([None, *table.columns[1:]])), ")")
        if kind == "external" and self.book.has_external:
            return Formula("SUM([1]May!$A$1:$B$2,", one, ")")
        if kind == "several" and len(self.book.sheets) > 2 and self.chance(35):
            ends = random.sample(self.book.sheets, 2)
            top, left = random.randint(1, 5), random.randint(1, 5)
            return Formula("SUM(", Reference(Area.at(ends[0], top, left, top, left), [(True, True)] * 2, ends), ")")
        return Formula("SUM(", one, ")")

    def new_result(self):
        self.result += 1
        return self.result + 0.5

    # Sheets

    def make(self):
        random, book = self.random, self.book
        for name in random.sample(NAMES, random.randint(2, 4)):
            if all(each.name.lower() != name.lower() for each in book.sheets):
                book.sheets.append(Sheet(name))
        if not self.is_simple:
            book.has_macros, book.has_external = self.chance(10), self.chance(30)
            for each in book.sheets[1:]:
                if self.chance(15):
                    each.state = random.choice(["hidden", "veryHidden"])
        shown = [each for each in book.sheets if each.state == "visible"]
        book.active, book.first_tab = random.choice(shown), shown[0]
        for sheet in book.sheets:
            self.make_cells(sheet)
        if not self.is_simple:
            for number, sheet in enumerate(book.sheets, 1):
                if self.chance(45):
                    self.make_table(sheet, number)
        self.make_names()
        for sheet in book.sheets:
            for row in range(1, 13):
                for column in range(1, 7):
                    if self.chance(12):
                        self.set(sheet, row, column, Cell(formula=self.formula(sheet), result=self.new_result(), style=random.randrange(5)))
            self.make_layout(sheet)
            if not self.is_simple:
                self.make_groups(sheet)
                self.make_objects(sheet)
        self.number_parts()
        return book

    def number_parts(self):
        """The numbers in the names of the files that the workbook gets."""
        drawings = [drawing for sheet in self.book.sheets for drawing in sheet.drawings]
        for number, each in enumerate(self.book.sheets, 1):
            each.number = number
        for number, each in enumerate(drawings, 1):
            each.number = number

    @staticmethod
    def set(sheet, row, column, cell):
        sheet.cells[sheet.key(row, column)] = cell

    def make_cells(self, sheet):
        random = self.random
        for row in range(1, 14):
            for column in range(1, 7):
                if self.chance(55):
                    value = random.randint(1, 4000) / 4 if self.chance(75) else random.choice(["tea", "a & b", " <x> ", "May!A1"])
                    self.set(sheet, row, column, Cell(value=value, style=random.randrange(5)))

    def make_table(self, sheet, number):
        """Rows 18 and after. The last column has a formula for all the rows. A blank table has one row, for its first record."""
        random = self.random
        is_blank = self.chance(20)
        rows, totals = 1 if is_blank else random.randint(1, 5), self.chance(50)
        top, bottom = 18, 18 + rows + totals
        ids = sheet.columns.ids[1:5]
        columns = [Column(name, each) for name, each in zip(("Item", "Price", "Piece's", "Total"), ids)]
        table = Table(f"Sales{number}", Area.at(sheet, top, 2, bottom, 5), columns, totals, is_blank)
        price = Field(table, columns[1], True) if self.chance(50) else Seen(None, top + 1, False, 3, False)
        parts = [price, "*2"]
        if self.chance(40):
            other = random.choice(self.book.sheets)
            parts += ["+", Reference(Area.at(other, 3, 2, 3, 2), [(True, True)] * 2, [other])]
        if self.chance(30):
            parts += ["/SUM(", Reference(Area.at(sheet, top + 1, 3, top + rows, 3), [(True, True)] * 2, [], True), ")"]
        if self.chance(20):
            parts += ["+N(", Seen(None, top, False, 4, False), ")"]
        columns[3].formula = Formula(*parts)
        for column, each in enumerate(columns, 2):
            self.set(sheet, top, column, Cell(value=each.name))
        for row in range(top + 1, top + 1 + rows):
            style = random.randrange(5)
            if is_blank:
                self.set(sheet, row, random.randint(2, 5), Cell(style=style))
                break
            for column, value in enumerate((f"item {row}", row * 1.5, row), 2):
                self.set(sheet, row, column, Cell(value=value, style=style))
            formula = Book.column_formula(table, columns[3], row)
            cell = Cell(formula=formula, result=self.new_result(), style=style)
            cell.column = columns[3]
            self.set(sheet, row, 5, cell)
        if totals:
            self.set(sheet, bottom, 2, Cell(value="All"))
            columns[3].total = "sum"
            formula = Formula("SUBTOTAL(109,", Field(table, columns[3]), ")")
            self.set(sheet, bottom, 5, Cell(formula=formula, result=self.new_result()))
            if self.chance(60):
                columns[1].total = "custom"
                prices = self.area_reference(sheet, sheet, top + 1, 3, top + rows, 3, self.chance(20))
                other = Reference(Area.at(sheet, bottom, 5, bottom, 5), [(self.chance(30), self.chance(30))] * 2)
                formula = Formula("SUM(", prices, ")", *random.choice([[], ["+", other], ["/", self.reference(sheet)]]))
                self.set(sheet, bottom, 3, Cell(formula=formula, result=self.new_result()))
        sheet.tables.append(table)
        if self.chance(40):
            self.set(sheet, bottom + random.randint(1, 3), random.randint(2, 7), Cell(value="below"))
        home = random.choice(self.book.sheets)
        area = self.area_reference(sheet, home, top + 1 - self.chance(30), 3, top + rows, 3, self.chance(60))
        self.set(home, 14, 1, Cell(formula=Formula("SUM(", area, ")"), result=self.new_result()))
        if self.chance(50):
            areas = [Area.at(sheet, top + 1, 3, top + rows, 3)]
            sheet.rules.append(Rule("conditionalFormatting", areas, Formula(Seen(None, top + 1, False, 3, False), ">10")))

    def make_names(self):
        random, book = self.random, self.book
        for number in range(random.randint(1, 3)):
            book.names.append(Name(f"rate_{number}", Formula(self.reference(None, True))))
        for sheet in book.sheets:
            if self.chance(40):
                book.names.append(Name("rate_0", Formula(self.reference(None, True)), sheet))
            if self.chance(30):
                areas = [self.area_reference(sheet, None, 1, 1, 14, 6, True)]
                parts = areas if self.chance(60) else [*areas, ",", self.area_reference(sheet, None, 16, 1, 25, 6, True)]
                book.names.append(Name("_xlnm.Print_Area", Formula(*parts), sheet))
            if self.chance(30):
                rows = self.area_reference(sheet, None, 1, 1, 2, 1, True)
                rows.area.ends["columns"] = None, None
                columns = self.area_reference(sheet, None, 1, 1, 1, 1, True)
                columns.area.ends["rows"] = None, None
                book.names.append(Name("_xlnm.Print_Titles", Formula(columns, ",", rows), sheet))

    def make_layout(self, sheet):
        random = self.random
        if self.chance(60):
            start = 1
            while start < 14 and self.chance(75):
                stop = start + random.randint(0, 3)
                attributes = {"width": random.randint(4, 30) + 0.5}
                if not self.is_simple:
                    attributes.update(random.choice([{}, {"hidden": 1}, {"outlineLevel": 1}, {"style": random.randint(1, 4)}]))
                sheet.widths.append((Area.at(sheet, 1, start, 1, stop), attributes))
                sheet.widths[-1][0].ends["rows"] = None, None
                start = stop + random.randint(1, 3)
        for row in range(1, 25):
            if self.chance(8):
                sheet.heights[sheet.rows.ids[row - 1]] = random.choice([{"ht": 31.5}, {"hidden": 1}, {"ht": 20, "outlineLevel": 1}])
        if self.chance(40):
            sheet.frozen = random.choice([[1, 0], [0, 1], [2, 1], [1, 3]])
        if self.chance(40):
            area = Area.at(sheet, 28, 1, 28 + random.randint(0, 2), random.randint(2, 4))
            sheet.merged.append(area)
            self.set(sheet, 28, 1, Cell(value="merged", style=1))

    def make_groups(self, sheet):
        """Formulas that share a text, and an array."""
        random = self.random
        if self.chance(50):
            row, column, across = random.randint(1, 5), random.randint(1, 5), self.chance(40)
            other = random.choice(self.book.sheets)
            signs = [(self.chance(40), self.chance(40)), (self.chance(40), self.chance(40))]
            for index in range(random.randint(2, 6)):
                right, down = (index, 0) if across else (0, index)
                ends = [(row + down * (not fixed), column + right * (not still)) for still, fixed in signs]
                ends[1] = ends[1][0] + 2, ends[1][1] + 1
                if ends[0][0] > ends[1][0] or ends[0][1] > ends[1][1]:
                    break
                area = Area.at(other, *ends[0], *ends[1])
                formula = Formula("SUM(", Reference(area, signs, [other] if other is not sheet else [], True), ")+", Reference(Area.at(sheet, 1, 1, 1, 1), [(True, True)] * 2))
                self.set(sheet, 2 + down, 9 + right, Cell(formula=formula, result=self.new_result(), shared=0))
        if self.chance(35):
            area = Area.at(sheet, 10, 9, 10 + random.randint(0, 2), 9 + random.randint(0, 1))
            formula = Formula(self.area_reference(sheet, sheet, 1, 1, 3, 2, self.chance(50)), "*2")
            top, bottom, left, right = area.box()
            for row in range(top, bottom + 1):
                for column in range(left, right + 1):
                    self.set(sheet, row, column, Cell(value=self.new_result()))
            self.set(sheet, top, left, Cell(formula=formula, result=self.new_result(), array=area))

    def make_objects(self, sheet):
        random = self.random
        if self.chance(35):
            sheet.filter = Area.at(sheet, 1, 1, random.randint(5, 13), random.randint(3, 6))
            if self.chance(50):
                sheet.filtered = [sheet.columns.ids[random.randint(0, 2)]]
        if self.chance(45):
            areas = [Area.at(sheet, 3, 2, random.randint(3, 9), random.randint(2, 4))]
            if self.chance(25):
                areas.append(Area.at(sheet, 11, 1, 12, 1))
            parts = [Seen(None, 3 - self.chance(30), False, 1, self.chance(50)), ">", Seen(random.choice([None, *self.book.sheets]), 2, True, 3, True)]
            if len(areas) > 1:
                parts[0] = Seen(None, 3, False, 1, True)
            sheet.rules.append(Rule("conditionalFormatting", areas, Formula(*parts)))
        if self.chance(45):
            areas = [Area.at(sheet, 2, 4, random.randint(2, 9), 4)]
            source = random.choice(self.book.sheets)
            formula = Formula(self.area_reference(source, None, 1, 1, random.randint(2, 6), 1, True))
            sheet.rules.append(Rule("dataValidation", areas, formula))
        if self.chance(40):
            target = random.choice(["https://example.com/a?b=c&d", random.choice(self.book.sheets)])
            sheet.links.append((Area.at(sheet, random.randint(1, 9), 1, 9, 1) if self.chance(20) else self.one_cell(sheet), target))
        for _ in range(random.randint(0, 2)):
            sheet.comments[sheet.key(random.randint(1, 12), random.randint(1, 6))] = f"Note {random.randint(1, 999)} on May!A1"
        for _ in range(random.randint(0, 2)):
            start = [(random.randint(1, 9), 1000 * random.randint(0, 9)), (random.randint(1, 15), 1000)]
            stop = [(start[0][0] + random.randint(0, 5), 500000), (start[1][0] + random.randint(0, 9), 90000)]
            chart = None
            if self.chance(65):
                source = random.choice(self.book.sheets)
                chart = [Formula(self.area_reference(source, None, 2, column, random.randint(3, 9), column, True)) for column in (1, 2)]
                if source.tables and self.chance(60):
                    first, last = source.tables[0].data()
                    chart = [Formula(self.area_reference(source, None, first, column, last, column, True)) for column in (2, 3)]
            sheet.drawings.append(Drawing(sheet, start, stop, random.choice(["twoCell", "twoCell", "oneCell", "absolute"]), chart))

    def one_cell(self, sheet):
        row, column = self.random.randint(1, 12), self.random.randint(1, 6)
        return Area.at(sheet, row, column, row, column)

    # Edits

    def edit(self):
        """An edit with what the model needs for it, in keys that start with an underscore."""
        random, book = self.random, self.book
        sheet = random.choice(book.sheets)
        kinds = ["putValue"] * 3 + ["putFormula"] * 2 + ["clear", "insertRows", "insertRows", "removeRows", "removeRows"]
        kinds += ["insertColumns", "insertColumns", "removeColumns", "removeColumns", "renameSheet", "renameSheet"]
        kinds += ["moveSheet", "moveSheet", "addSheet", "removeSheet", "reopen"]
        tables = [table for each in book.sheets for table in each.tables]
        kinds += ["addRows"] * 3 if tables else []
        kind = random.choice(kinds)
        if kind == "putValue":
            row, column = random.randint(1, 22), random.randint(1, 9)
            value = random.randint(1, 900) / 4 if self.chance(75) else f"new & <{random.randint(1, 10**6)}>"
            if isinstance(value, str) and any(row == table.area.places("rows")[0] for table in sheet.tables):
                value = 7.5
            return {"op": kind, "sheet": sheet.name, "row": row, "column": column, "value": value}
        if kind == "putFormula":
            row, column = random.randint(1, 13), random.randint(1, 7)
            formula = self.formula(sheet)
            return {"op": kind, "sheet": sheet.name, "row": row, "column": column, "text": formula.text(book), "_formula": formula}
        if kind == "clear":
            return {"op": kind, "sheet": sheet.name, "row": random.randint(1, 13), "column": random.randint(1, 7)}
        if kind in ("insertRows", "removeRows"):
            place = random.randint(1, 32) if self.chance(60) else random.randint(18, 24)
            return {"op": kind, "sheet": sheet.name, "place": place, "count": random.choice([1, 1, 2, 3])}
        if kind in ("insertColumns", "removeColumns"):
            return {"op": kind, "sheet": sheet.name, "place": random.randint(1, 11), "count": random.choice([1, 1, 2])}
        if kind == "renameSheet":
            name = random.choice([sheet.name.upper(), *NAMES, "Copy of " + sheet.name[:20], random.choice(BAD_NAMES)])
            return {"op": kind, "sheet": sheet.name, "name": name}
        if kind == "moveSheet":
            return {"op": kind, "sheet": sheet.name, "place": random.randint(1, len(book.sheets))}
        if kind == "addSheet":
            return {"op": kind, "name": random.choice([*NAMES, random.choice(BAD_NAMES)])}
        if kind == "removeSheet":
            return {"op": kind, "sheet": sheet.name}
        if kind == "addRows":
            table = random.choice(tables)
            rows = []
            for _ in range(random.randint(1, 3)):
                rows.append([None if column.formula else random.choice(["more", 12.25, 3.0, None]) for column in table.columns])
                if self.chance(15):
                    rows[-1][-1] = 99.5
            return {"op": kind, "table": table.name, "rows": rows}
        return {"op": "reopen"}


# The file


def element(name, attributes, content=""):
    text = "".join(f" {key}={quoteattr(str(value))}" for key, value in attributes.items() if value is not None)
    return f"<{name}{text}>{content}</{name}>" if content else f"<{name}{text}/>"


class Writer:
    """Write a book of the model as a file. It is used before any edit."""

    def __init__(self, book):
        self.book, self.parts, self.types = book, {}, {}
        self.strings = {}

    def add(self, name, content, kind=None):
        self.parts[name] = content if isinstance(content, bytes) else (XML + content).encode()
        if kind:
            self.types[name] = kind if "/" in kind else f"application/vnd.openxmlformats-officedocument.{kind}+xml"

    def add_relations(self, name, relations):
        folder, _, base = name.rpartition("/")
        content = "".join(
            element("Relationship", {"Id": key, "Type": kind if "://" in kind else f"{RELATIONS}/{kind}", "Target": target, "TargetMode": "External" if "://" in target else None})
            for key, (kind, target) in relations.items()
        )
        self.add(f"{folder}/_rels/{base}.rels".lstrip("/"), f'<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">{content}</Relationships>')

    def save(self, path):
        book, sheets = self.book, []
        relations = {"rId90": ("styles", "styles.xml"), "rId91": ("theme", "theme/theme1.xml"), "rId92": ("sharedStrings", "sharedStrings.xml")}
        for number, sheet in enumerate(book.sheets, 1):
            self.write_sheet(number, sheet)
            relations[f"rId{number}"] = "worksheet", f"worksheets/sheet{number}.xml"
            state = None if sheet.state == "visible" else sheet.state
            sheets.append(element("sheet", {"name": sheet.name, "sheetId": number * 3, "state": state, "r:id": f"rId{number}"}))
        external = ""
        if book.has_external:
            relations["rId93"] = "externalLink", "externalLinks/externalLink1.xml"
            external = '<externalReferences><externalReference r:id="rId93"/></externalReferences>'
            self.add("xl/externalLinks/externalLink1.xml", f'<externalLink xmlns="{SPREADSHEET}" xmlns:r="{RELATIONS}"><externalBook r:id="rId1"><sheetNames><sheetName val="May"/></sheetNames></externalBook></externalLink>', "spreadsheetml.externalLink")
            self.add_relations("xl/externalLinks/externalLink1.xml", {"rId1": ("externalLinkPath", "https://example.com/May.xlsx")})
        if book.has_macros:
            relations["rId94"] = "http://schemas.microsoft.com/office/2006/relationships/vbaProject", "vbaProject.bin"
            self.add("xl/vbaProject.bin", b"macros that name May!A1", "application/vnd.ms-office.vbaProject")
        names = "".join(
            element("definedName", {"name": name.name, "localSheetId": None if name.sheet is None else book.sheets.index(name.sheet)}, escape(name.formula.text(book)))
            for name in book.names
        )
        view = {"xWindow": 1, "firstSheet": book.sheets.index(book.first_tab) or None, "activeTab": book.sheets.index(book.active) or None}
        self.add(
            "xl/workbook.xml",
            f'<workbook xmlns="{SPREADSHEET}" xmlns:r="{RELATIONS}"><bookViews>{element("workbookView", view)}</bookViews><sheets>{"".join(sheets)}</sheets>'
            f'{external}{names and f"<definedNames>{names}</definedNames>"}<calcPr calcId="191029"/></workbook>',
            "application/vnd.ms-excel.sheet.macroEnabled.main+xml" if book.has_macros else "spreadsheetml.sheet.main",
        )
        self.add_relations("xl/workbook.xml", relations)
        self.write_common()
        with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as archive:
            for name, data in self.parts.items():
                archive.writestr(zipfile.ZipInfo(name, (2026, 1, 1, 0, 0, 0)), data, zipfile.ZIP_DEFLATED)

    def write_common(self):
        strings = "".join(f'<si><t xml:space="preserve">{escape(each)}</t></si>' for each in self.strings)
        self.add("xl/sharedStrings.xml", f'<sst xmlns="{SPREADSHEET}">{strings}</sst>', "spreadsheetml.sharedStrings")
        formats = "".join(element("numFmt", {"numFmtId": 170 + index, "formatCode": each}) for index, each in enumerate(FORMATS))
        styles = "".join(f'<xf numFmtId="{170 + index if index else 0}" fontId="{index % 2}" fillId="0" borderId="0" xfId="0"/>' for index in range(len(FORMATS)))
        self.add(
            "xl/styles.xml",
            f'<styleSheet xmlns="{SPREADSHEET}"><numFmts count="{len(FORMATS)}">{formats}</numFmts><fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><name val="Calibri"/></font></fonts>'
            '<fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills><borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
            f'<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs><cellXfs count="{len(FORMATS)}">{styles}</cellXfs><dxfs count="1"><dxf><font><b/></font></dxf></dxfs></styleSheet>',
            "spreadsheetml.styles",
        )
        colors = "".join(f'<a:{name}><a:srgbClr val="4472C4"/></a:{name}>' for name in "dk1 lt1 dk2 lt2 accent1 accent2 accent3 accent4 accent5 accent6 hlink folHlink".split())
        fonts = "".join(f'<a:{name}><a:latin typeface="Calibri"/><a:ea typeface=""/><a:cs typeface=""/></a:{name}>' for name in ("majorFont", "minorFont"))
        fill, line = '<a:solidFill><a:schemeClr val="phClr"/></a:solidFill>', '<a:ln><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:ln>'
        effect = "<a:effectStyle><a:effectLst/></a:effectStyle>"
        self.add(
            "xl/theme/theme1.xml",
            f'<a:theme xmlns:a="{DRAWING}/main" name="May"><a:themeElements><a:clrScheme name="x">{colors}</a:clrScheme><a:fontScheme name="x">{fonts}</a:fontScheme><a:fmtScheme name="x"><a:fillStyleLst>{fill * 3}</a:fillStyleLst><a:lnStyleLst>{line * 3}</a:lnStyleLst>'
            f"<a:effectStyleLst>{effect * 3}</a:effectStyleLst><a:bgFillStyleLst>{fill * 3}</a:bgFillStyleLst></a:fmtScheme></a:themeElements></a:theme>",
            "theme",
        )
        self.add("docProps/app.xml", '<Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/extended-properties"><Application>May!A1</Application></Properties>', "extended-properties")
        self.add_relations("", {"rId1": ("officeDocument", "xl/workbook.xml"), "rId2": ("extended-properties", "docProps/app.xml")})
        overrides = "".join(element("Override", {"PartName": "/" + name, "ContentType": kind}) for name, kind in self.types.items())
        self.add(
            "[Content_Types].xml",
            '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
            '<Default Extension="xml" ContentType="application/xml"/><Default Extension="png" ContentType="image/png"/><Default Extension="vml" ContentType="application/vnd.openxmlformats-officedocument.vmlDrawing"/>'
            f"{overrides}</Types>",
        )

    def write_sheet(self, number, sheet):
        book, relations = self.book, {}
        name = f"xl/worksheets/sheet{number}.xml"
        view = {"tabSelected": 1 if sheet is book.active else None, "workbookViewId": 0}
        text = f"<sheetViews>{element('sheetView', view, self.pane(sheet))}</sheetViews>"
        widths = "".join(
            element("col", {"min": area.places("columns")[0], "max": area.places("columns")[1], "customWidth": 1, **attributes}) for area, attributes in sheet.widths
        )
        text += widths and f"<cols>{widths}</cols>"
        text += f"<sheetData>{self.rows(sheet)}</sheetData>"
        if sheet.filter:
            start = sheet.filter.places("columns")[0]
            columns = "".join(element("filterColumn", {"colId": sheet.columns.place(each) - start}, '<filters><filter val="tea"/></filters>') for each in sheet.filtered)
            text += element("autoFilter", {"ref": sheet.filter.text()}, columns)
        if sheet.merged:
            text += element("mergeCells", {"count": len(sheet.merged)}, "".join(element("mergeCell", {"ref": area.text()}) for area in sheet.merged))
        validations = ""
        for index, rule in enumerate(sheet.rules, 1):
            areas, formula = " ".join(area.text() for area in rule.areas), escape(rule.formula.text(book))
            if rule.kind == "dataValidation":
                validations += element(rule.kind, {"type": "list", "sqref": areas}, f"<formula1>{formula}</formula1>")
            else:
                text += element(rule.kind, {"sqref": areas}, element("cfRule", {"type": "expression", "dxfId": 0, "priority": index}, f"<formula>{formula}</formula>"))
        text += validations and element("dataValidations", {"count": validations.count("</dataValidation>")}, validations)
        links = ""
        for index, (area, target) in enumerate(sheet.links, 1):
            if isinstance(target, Sheet):
                links += element("hyperlink", {"ref": area.text(), "location": link_to(target), "display": "x"})
            else:
                relations[f"rId{index}"] = "hyperlink", target
                links += element("hyperlink", {"ref": area.text(), "r:id": f"rId{index}"})
        text += links and f"<hyperlinks>{links}</hyperlinks>"
        text += '<pageMargins left="0.7" right="0.7" top="0.75" bottom="0.75" header="0.3" footer="0.3"/>'
        if sheet.drawings:
            relations["rId50"] = "drawing", f"../drawings/drawing{number}.xml"
            text += '<drawing r:id="rId50"/>'
            self.write_drawings(number, sheet)
        if sheet.comments:
            relations["rId51"] = "vmlDrawing", f"../drawings/vmlDrawing{number}.vml"
            relations["rId52"] = "comments", f"../comments{number}.xml"
            text += '<legacyDrawing r:id="rId51"/>'
            self.write_comments(number, sheet)
        for index, table in enumerate(sheet.tables):
            relations["rId53"] = "table", f"../tables/table{number}.xml"
            text += '<tableParts count="1"><tablePart r:id="rId53"/></tableParts>'
            self.write_table(number, table)
        self.add(name, f'<worksheet xmlns="{SPREADSHEET}" xmlns:r="{RELATIONS}">{text}</worksheet>', "spreadsheetml.worksheet")
        if relations:
            self.add_relations(name, relations)

    @staticmethod
    def pane(sheet):
        columns, rows = sheet.frozen
        if not columns and not rows:
            return ""
        active = {(True, True): "bottomRight", (True, False): "topRight", (False, True): "bottomLeft"}[columns > 0, rows > 0]
        return element("pane", {"xSplit": columns or None, "ySplit": rows or None, "topLeftCell": f"{letters(columns + 1)}{rows + 1}", "activePane": active, "state": "frozen"})

    def rows(self, sheet):
        rows = {sheet.rows.place(each): [] for each in sheet.heights}
        for key, cell in sheet.cells.items():
            row, column = sheet.place(key)
            rows.setdefault(row, []).append((column, cell))
        shared = sorted(sheet.place(key) for key, cell in sheet.cells.items() if cell.shared is not None)
        text = ""
        for row, cells in sorted(rows.items()):
            attributes = {"r": row, **sheet.heights.get(sheet.rows.ids[row - 1], {})}
            if "ht" in attributes:
                attributes["customHeight"] = 1
            text += element("row", attributes, "".join(self.cell(sheet, row, column, cell, shared) for column, cell in sorted(cells, key=lambda pair: pair[0])))
        return text

    def cell(self, sheet, row, column, cell, shared):
        # POI gives the style of the column to a cell without the attribute, though its default is 0.
        attributes = {"r": f"{letters(column)}{row}", "s": cell.style}
        if cell.formula:
            formula = {}
            text = escape(cell.formula.text(self.book))
            if cell.array:
                formula = {"t": "array", "ref": cell.array.text()}
            elif cell.shared is not None:
                formula = {"t": "shared", "si": cell.shared}
                if shared[0] == (row, column):
                    formula["ref"] = f"{letters(column)}{row}:{letters(shared[-1][1])}{shared[-1][0]}"
                else:
                    text = ""
            return element("c", attributes, element("f", formula, text) + f"<v>{cell.result}</v>")
        if isinstance(cell.value, str):
            index = self.strings.setdefault(cell.value, len(self.strings))
            return element("c", {**attributes, "t": "s"}, f"<v>{index}</v>")
        return element("c", attributes, f"<v>{cell.value}</v>" if cell.value is not None else "")

    def write_drawings(self, number, sheet):
        text, relations = "", {}
        for index, drawing in enumerate(sheet.drawings, 1):
            ends = "".join(
                f"<xdr:{name}><xdr:col>{end[0][0] - 1}</xdr:col><xdr:colOff>{end[0][1]}</xdr:colOff><xdr:row>{end[1][0] - 1}</xdr:row><xdr:rowOff>{end[1][1]}</xdr:rowOff></xdr:{name}>"
                for name, end in (("from", drawing.start), ("to", drawing.stop))
            )
            box = '<a:off x="0" y="0"/><a:ext cx="9" cy="9"/>'
            if drawing.chart:
                relations[f"rId{index}"] = "chart", f"../charts/chart{drawing.number}.xml"
                content = (
                    f'<xdr:graphicFrame macro=""><xdr:nvGraphicFramePr><xdr:cNvPr id="{index}" name="Chart {index}"/><xdr:cNvGraphicFramePr/></xdr:nvGraphicFramePr><xdr:xfrm>{box}</xdr:xfrm>'
                    f'<a:graphic><a:graphicData uri="{DRAWING}/chart"><c:chart xmlns:c="{DRAWING}/chart" r:id="rId{index}"/></a:graphicData></a:graphic></xdr:graphicFrame>'
                )
                self.write_chart(drawing.number, drawing.chart)
            else:
                relations[f"rId{index}"] = "image", f"../media/image{drawing.number}.png"
                self.add(f"xl/media/image{drawing.number}.png", PICTURE)
                content = (
                    f'<xdr:pic><xdr:nvPicPr><xdr:cNvPr id="{index}" name="Picture {index}"/><xdr:cNvPicPr/></xdr:nvPicPr><xdr:blipFill><a:blip r:embed="rId{index}"/><a:stretch><a:fillRect/></a:stretch></xdr:blipFill>'
                    f'<xdr:spPr><a:xfrm>{box}</a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></xdr:spPr></xdr:pic>'
                )
            text += element("xdr:twoCellAnchor", {"editAs": drawing.moves}, f"{ends}{content}<xdr:clientData/>")
        name = f"xl/drawings/drawing{number}.xml"
        self.add(name, f'<xdr:wsDr xmlns:xdr="{DRAWING}/spreadsheetDrawing" xmlns:a="{DRAWING}/main" xmlns:r="{RELATIONS}">{text}</xdr:wsDr>', "drawing")
        self.add_relations(name, relations)

    def write_chart(self, number, chart):
        names, values = (escape(each.text(self.book)) for each in chart)
        self.add(
            f"xl/charts/chart{number}.xml",
            f'<c:chartSpace xmlns:c="{DRAWING}/chart" xmlns:a="{DRAWING}/main"><c:chart><c:plotArea><c:layout/><c:barChart><c:barDir val="col"/><c:grouping val="clustered"/><c:ser><c:idx val="0"/><c:order val="0"/><c:tx><c:v>May!A1</c:v></c:tx>'
            f'<c:cat><c:strRef><c:f>{names}</c:f></c:strRef></c:cat><c:val><c:numRef><c:f>{values}</c:f></c:numRef></c:val></c:ser><c:axId val="1"/><c:axId val="2"/></c:barChart>'
            '<c:catAx><c:axId val="1"/><c:scaling/><c:axPos val="b"/><c:crossAx val="2"/></c:catAx><c:valAx><c:axId val="2"/><c:scaling/><c:axPos val="l"/><c:crossAx val="1"/></c:valAx></c:plotArea></c:chart></c:chartSpace>',
            "drawingml.chart",
        )

    def write_comments(self, number, sheet):
        places = sorted((sheet.place(key), text) for key, text in sheet.comments.items())
        comments = "".join(f'<comment ref="{letters(column)}{row}" authorId="0"><text><t>{text}</t></text></comment>' for (row, column), text in places)
        self.add(f"xl/comments{number}.xml", f'<comments xmlns="{SPREADSHEET}"><authors><author>May</author></authors><commentList>{comments}</commentList></comments>', "spreadsheetml.comments")
        shapes = "".join(
            f'<v:shape id="s{index}" type="#_x0000_t202" style="position:absolute"><x:ClientData ObjectType="Note"><x:MoveWithCells/><x:SizeWithCells/><x:Anchor>{column}, 15, {row}, 2, {column + 2}, 15, {row + 4}, 2</x:Anchor><x:Row>{row - 1}</x:Row><x:Column>{column - 1}</x:Column></x:ClientData></v:shape>'
            for index, ((row, column), _) in enumerate(places)
        )
        self.add(f"xl/drawings/vmlDrawing{number}.vml", f'<xml xmlns:v="urn:schemas-microsoft-com:vml" xmlns:x="urn:schemas-microsoft-com:office:excel">{shapes}</xml>')

    def write_table(self, number, table):
        columns = ""
        for index, column in enumerate(table.columns, 1):
            content = f"<calculatedColumnFormula>{escape(column.formula.text(self.book))}</calculatedColumnFormula>" if column.formula else ""
            if column.total == "custom":
                formula = table.sheet.at(table.area.box()[1], table.sheet.columns.place(column.identity)).formula
                content += f"<totalsRowFormula>{escape(formula.text(self.book))}</totalsRowFormula>"
            label = "All" if table.has_totals and index == 1 else None
            columns += element("tableColumn", {"id": index, "name": column.name, "totalsRowLabel": label, "totalsRowFunction": column.total}, content)
        top, bottom, left, right = table.area.box()
        filtered = f"{letters(left)}{top}:{letters(right)}{bottom - table.has_totals}"
        attributes = {"xmlns": SPREADSHEET, "id": number, "name": table.name, "displayName": table.name, "ref": table.area.text()}
        attributes.update({"totalsRowCount": 1} if table.has_totals else {"totalsRowShown": 0})
        attributes.update({"insertRow": 1} if table.is_blank else {})
        content = element("autoFilter", {"ref": filtered}) + element("tableColumns", {"count": len(table.columns)}, columns) + '<tableStyleInfo name="TableStyleLight1"/>'
        self.add(f"xl/tables/table{number}.xml", element("table", attributes, content), "spreadsheetml.table")


def link_to(sheet):
    return "'" + sheet.name.replace("'", "''") + "'!B2"


def start_of(seed, number):
    """The workbook of the model before its edits."""
    return Maker(Random(f"{seed}/{number}")).make()


def sequence(seed, number, path=None):
    """Make a workbook, write it if there is a path, and make its edits. Answer the workbook of the model
    afterwards, the edits and what became of each: None, or why it is refused."""
    maker = Maker(Random(f"{seed}/{number}"))
    book = maker.make()
    if path:
        Writer(book).save(path)
    edits, results = [], []
    for _ in range(NUMBER_OF_EDITS):
        edits.append(maker.edit())
        results.append(book.apply(edits[-1]))
    return book, edits, results


def free_a_sheet(sheet, book):
    """Most sheets have a formula that needs them. Take the formulas that need this one away."""

    def needs_it(formula):
        return any(each.is_on(sheet, book) for each in formula.references())

    book.names = [name for name in book.names if name.sheet is sheet or not needs_it(name.formula)]
    for home, key, cell in list(book.cell_formulas()):
        if home is not sheet and (needs_it(cell.formula) or list(cell.formula.names())):
            home.cells[key] = Cell(7.5)


def write_simple(folder, count, seed):
    """One edit of the rows, the columns or the sheets for each workbook."""
    lines = []
    for number in range(1, count + 1):
        maker = Maker(Random(f"{seed}/simple/{number}"), is_simple=True)
        book = maker.make()
        kind, edit = SIMPLE_EDITS[number % len(SIMPLE_EDITS)], {}
        if kind == "removeSheet":
            free_a_sheet(maker.random.choice(book.sheets), book)
        Writer(book).save(folder / f"{number}.xlsx")
        # An edit that has to be refused gets a few more tries.
        for _ in range(4):
            edit = {}
            while edit.get("op") != kind or edit.get("name") in BAD_NAMES:
                edit = maker.edit()
            if deepcopy(book).apply(edit) is None:
                break
        (folder / f"{number}.json").write_text(json.dumps([edit], ensure_ascii=False), encoding="utf-8")
        lines.append("\t".join([f"{number}.xlsx", *(str(edit.get(key, "")) for key in ("op", "sheet", "place", "count", "name"))]))
    (folder / "edits.tsv").write_text("\n".join(lines), encoding="utf-8")
    print(f"{count} simple workbooks with one edit each")


def main():
    folder, count = Path(sys.argv[1]), int(sys.argv[2])
    seed = int(sys.argv[3]) if len(sys.argv) > 3 else 1
    folder.mkdir(parents=True, exist_ok=True)
    if "--simple" in sys.argv:
        return write_simple(folder, count, seed)
    for number in range(1, count + 1):
        path = folder / f"{number}.xlsx"
        book, edits, _ = sequence(seed, number, path)
        if book.has_macros:
            path.rename(path.with_suffix(".xlsm"))
        edits = [{key: value for key, value in edit.items() if key[0] != "_"} for edit in edits]
        (folder / f"{number}.json").write_text(json.dumps(edits, ensure_ascii=False), encoding="utf-8")
    (folder / "seed.txt").write_text(str(seed))
    print(f"{count} workbooks with {NUMBER_OF_EDITS} edits each")


if __name__ == "__main__":
    main()
