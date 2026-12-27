"""A second model of a workbook, to predict what an edit has to give.

The model shares no code and no method with the library. The library shifts the
numbers in the texts of a file. Here, each row, each column and each sheet has an
identity that it keeps, and a formula holds the identities of the cells that it
uses. An edit changes only the lists of identities, and the text of a formula is
made from them at the end.

random_edits.py makes a workbook of it with formulas between sheets, names, tables,
charts, rules, comments and drawings. Book.apply(edit) changes it, or answers why
the edit has to be refused, and then changes nothing. The model also knows which
results of formulas must go: see Cell.
"""

import re
from collections import namedtuple

LAST_ROW, LAST_COLUMN = 1048576, 16384
ROWS, COLUMNS = 90, 40  # The first ones, which are enough for all that is used.


def letters(number):
    text = ""
    while number:
        number, rest = divmod(number - 1, 26)
        text = chr(65 + rest) + text
    return text


def quoted(name):
    return "'" + name.replace("'", "''") + "'"


class Axis:
    """The rows or the columns of a sheet, as a list of identities."""

    def __init__(self, size):
        self.ids = list(range(size))
        self.next = size
        self.count()

    def count(self):
        self.places = {each: place for place, each in enumerate(self.ids, 1)}

    def place(self, identity):
        return self.places.get(identity)

    def insert(self, place, count):
        new = list(range(self.next, self.next + count))
        self.next += count
        self.ids[place - 1 : place - 1] = new
        self.count()
        return new

    def remove(self, place, count):
        gone = self.ids[place - 1 : place - 1 + count]
        del self.ids[place - 1 : place - 1 + count]
        self.count()
        return gone


class Area:
    """Cells from one corner to another. A whole column has no rows: None."""

    def __init__(self, sheet, top, left, bottom, right):
        self.sheet = sheet
        self.ends = {"rows": (top, bottom), "columns": (left, right)}

    @classmethod
    def at(cls, sheet, top, left, bottom, right):
        """From places, which count from 1."""
        rows, columns = sheet.rows.ids, sheet.columns.ids
        return cls(sheet, rows[top - 1], columns[left - 1], rows[bottom - 1], columns[right - 1])

    def copy(self):
        (top, bottom), (left, right) = self.ends["rows"], self.ends["columns"]
        return Area(self.sheet, top, left, bottom, right)

    def places(self, kind):
        first, last = self.ends[kind]
        if first is None:
            return 1, LAST_ROW if kind == "rows" else LAST_COLUMN
        axis = getattr(self.sheet, kind)
        return axis.place(first), axis.place(last)

    def box(self):
        return (*self.places("rows"), *self.places("columns"))

    def without(self, kind, gone):
        """The area when these identities go, or None when nothing stays."""
        first, last = self.ends[kind]
        if first is None:
            return self
        ids = getattr(self.sheet, kind).ids
        start, stop = ids.index(first), ids.index(last)
        kept = [each for each in ids[start : stop + 1] if each not in gone]
        if not kept:
            return None
        new = self.copy()
        new.ends[kind] = kept[0], kept[-1]
        return new

    def is_split_by(self, change):
        start, stop = self.places(change.kind)
        if change.inserts:
            return start < change.place <= stop
        first, last = change.place, change.place + change.count - 1
        return first <= stop and last >= start and not (first <= start and last >= stop)

    def is_cell(self):
        top, bottom, left, right = self.box()
        return top == bottom and left == right

    def text(self):
        top, bottom, left, right = self.box()
        first = f"{letters(left)}{top}"
        return first if self.is_cell() else f"{first}:{letters(right)}{bottom}"


class Reference:
    """A place in a formula: an area with its dollar signs, on the sheet of the formula, on
    another one, or on all those between two."""

    def __init__(self, area, fixed, sheets=(), is_area=False):
        self.area, self.fixed, self.sheets, self.is_area = area, fixed, sheets, is_area

    def copy(self, area=None):
        return Reference(area or self.area, self.fixed, self.sheets, self.is_area)

    def is_on(self, sheet, book):
        if len(self.sheets) < 2:
            return self.area.sheet is sheet
        return sheet in book.between(*self.sheets)

    def corner(self, end):
        """The end 0 or 1. The signs are those of its column and of its row."""
        text = ""
        for kind, sign, name in (("columns", self.fixed[end][0], letters), ("rows", self.fixed[end][1], str)):
            if self.area.ends[kind][0] is not None:
                text += "$" * sign + name(self.area.places(kind)[end])
        return text

    def text(self, book):
        prefix = ""
        if len(self.sheets) == 1:
            prefix = quoted(self.sheets[0].name) + "!"
        elif self.sheets:
            first, last = sorted(self.sheets, key=book.sheets.index)
            prefix = quoted(first.name + ":" + last.name) + "!"
        return prefix + self.corner(0) + (":" + self.corner(1) if self.is_area else "")


# The cells of a table, or of one of its columns, or the one of a column in the same row.
Field = namedtuple("Field", "table column this_row", defaults=(None, False))

# A cell as the first cell of a rule sees it, by its place: the others see the one that is as far away.
Seen = namedtuple("Seen", "sheet row row_fixed column column_fixed")


class Formula:
    """Texts, references, fields of tables, names, and the seen cells of a rule."""

    def __init__(self, *parts):
        self.parts = list(parts)

    def of(self, kind):
        return [part for part in self.parts if isinstance(part, kind)]

    def references(self):
        return self.of(Reference)

    def tables(self):
        return self.of(Field)

    def names(self):
        return self.of(Name)

    def replace(self, change):
        self.parts = [change(part) if isinstance(part, Reference) else part for part in self.parts]

    def text(self, book):
        found = []
        for part in self.parts:
            if isinstance(part, Reference):
                found.append(part.text(book))
            elif isinstance(part, Field):
                table, column, this_row = part
                name = column and re.sub(r"(['#\[\]@])", r"'\1", column.name)
                if this_row:
                    found.append(f"{table.name}[[#This Row],[{name}]]")
                else:
                    found.append(table.name + (f"[{name}]" if column else ""))
            elif isinstance(part, Seen):
                prefix = quoted(part.sheet.name) + "!" if part.sheet else ""
                found.append(f"{prefix}{'$' * part.column_fixed}{letters(part.column)}{'$' * part.row_fixed}{part.row}")
            elif isinstance(part, Name):
                found.append((quoted(part.sheet.name) + "!" if part.is_called_from_outside else "") + part.name)
            else:
                found.append(part)
        return "".join(found)

    def has(self, word):
        return any(isinstance(part, str) and word in part for part in self.parts)


class Name:
    def __init__(self, name, formula, sheet=None):
        self.name, self.formula, self.sheet = name, formula, sheet
        self.is_called_from_outside = False


class Cell:
    """A value or a formula. The result of a formula must go when a cell that it uses changes.
    It may also go when the library cannot be sure. So a result has two notes, and only
    a result that may not go has to be there at the end."""

    def __init__(self, value=None, formula=None, style=0, result=None, array=None, shared=None):
        self.value, self.formula, self.style, self.result = value, formula, style, result
        self.array, self.shared = array, shared
        self.column = None  # The one of a table that gave the formula.
        self.must_go = self.may_go = formula is not None and result is None


class Column:
    """A column of a table. Its total is a function such as sum, or custom when the cell has a formula of its own."""

    def __init__(self, name, identity, formula=None, total=None):
        self.name, self.identity, self.formula, self.total = name, identity, formula, total


class Table:
    """One that is blank has no data: its only row is the place of the first record."""

    def __init__(self, name, area, columns, has_totals, is_blank=False):
        self.name, self.area, self.columns, self.has_totals, self.is_blank = name, area, columns, has_totals, is_blank

    @property
    def sheet(self):
        return self.area.sheet

    def data(self):
        """The places of the first and the last row of data."""
        top, bottom = self.area.places("rows")
        return top + 1, bottom - self.has_totals


class Rule:
    """A conditional format or a data validation. Its formula has seen cells, and references
    when all of a place has dollar signs."""

    def __init__(self, kind, areas, formula):
        self.kind, self.areas, self.formula = kind, areas, formula


class Drawing:
    """A picture or a chart over the cells, with the offsets of its two corners."""

    def __init__(self, sheet, start, stop, moves, chart=None):
        self.sheet, self.start, self.stop, self.moves, self.chart = sheet, start, stop, moves, chart
        self.number = None  # In the name of its file.


class Sheet:
    def __init__(self, name, state="visible"):
        self.name, self.state = name, state
        self.number = None  # In the name of its file, for a sheet that was there at the start.
        self.rows, self.columns = Axis(ROWS), Axis(COLUMNS)
        self.cells = {}
        self.merged, self.widths, self.rules, self.links, self.drawings, self.tables = [], [], [], [], [], []
        self.heights, self.comments = {}, {}
        self.frozen = [0, 0]  # The columns and the rows that stay on the screen.
        self.filter = None
        self.filtered = []  # The columns with a condition.

    def key(self, row, column):
        return self.rows.ids[row - 1], self.columns.ids[column - 1]

    def at(self, row, column):
        return self.cells.get(self.key(row, column))

    def place(self, key):
        return self.rows.place(key[0]), self.columns.place(key[1])

    def column_formulas(self):
        """The columns of tables with a formula for their new rows."""
        return [column for table in self.tables for column in table.columns if column.formula]

    def style_for_new(self, column):
        for area, attributes in self.widths:
            start, stop = area.places("columns")
            if start <= column <= stop:
                return attributes.get("style", 0)
        return 0


class Change:
    """Rows or columns that come before a place, or go from it."""

    def __init__(self, sheet, kind, inserts, place, count):
        self.sheet, self.kind, self.inserts, self.place, self.count = sheet, kind, inserts, place, count

    def new_place(self, number):
        """Where a row or a column goes, or None."""
        if number < self.place:
            return number
        if self.inserts:
            return number + self.count
        return number - self.count if number >= self.place + self.count else None

    def new_places(self, start, stop):
        """Where an area goes, or None."""
        if self.inserts:
            return self.new_place(start), self.new_place(stop)
        kept = [self.new_place(each) for each in range(start, stop + 1)]
        kept = [each for each in kept if each]
        return (kept[0], kept[-1]) if kept else None


class Refusal(Exception):
    pass


def intersect(one, other):
    return one[0] <= other[1] and other[0] <= one[1] and one[2] <= other[3] and other[2] <= one[3]


class Book:
    def __init__(self):
        self.sheets, self.names = [], []
        self.active = self.first_tab = None
        self.has_macros = self.has_external = False

    # What it holds

    def sheet(self, name):
        return next(each for each in self.sheets if each.name == name)

    def table(self, name):
        return next(each for sheet in self.sheets for each in sheet.tables if each.name == name)

    def between(self, one, other):
        first, last = sorted((self.sheets.index(one), self.sheets.index(other)))
        return self.sheets[first : last + 1]

    def charts(self, but=None):
        for sheet in self.sheets:
            for drawing in sheet.drawings:
                if drawing.chart and sheet is not but:
                    yield from drawing.chart

    def cell_formulas(self):
        for sheet in self.sheets:
            for key, cell in sheet.cells.items():
                if cell.formula:
                    yield sheet, key, cell

    def rules(self):
        for sheet in self.sheets:
            for rule in sheet.rules:
                yield sheet, rule

    # The edits

    def apply(self, edit):
        """Answer None, or why the edit has to be refused."""
        try:
            getattr(self, edit["op"])(**{key.lstrip("_"): value for key, value in edit.items() if key != "op"})
        except Refusal as reason:
            return str(reason)
        return None

    def reopen(self):
        pass

    def putValue(self, sheet, row, column, value):
        sheet = self.sheet(sheet)
        self.check_free(sheet, row, column, isinstance(value, str))
        self.put(sheet, row, column, Cell(value=value))

    def putFormula(self, sheet, row, column, text, formula):
        sheet = self.sheet(sheet)
        self.check_free(sheet, row, column, False)
        self.put(sheet, row, column, Cell(formula=formula))

    def clear(self, sheet, row, column):
        sheet = self.sheet(sheet)
        self.check_free(sheet, row, column, False)
        if sheet.at(row, column):
            self.put(sheet, row, column, Cell())

    def check_free(self, sheet, row, column, is_text):
        here = (row, row, column, column)
        for cell in sheet.cells.values():
            if cell.array and not cell.array.is_cell() and intersect(cell.array.box(), here):
                raise Refusal("the cell is in an array")
        for area in sheet.merged:
            box = area.box()
            if intersect(box, here) and (box[0], box[2]) != (row, column):
                raise Refusal("the cell is hidden by a merged one")
        for table in sheet.tables:
            box = table.area.box()
            if intersect(box, here):
                if table.has_totals and row == box[1]:
                    raise Refusal("the cell is a total")
                if row == box[0] and not is_text:
                    raise Refusal("the cell is a header")

    def put(self, sheet, row, column, cell):
        old = sheet.at(row, column)
        cell.style = old.style if old else sheet.style_for_new(column)
        sheet.cells[sheet.key(row, column)] = cell
        if cell.value is not None or cell.formula:
            for table in sheet.tables:
                if intersect((row, row, column, column), (*table.data(), *table.area.box()[2:])):
                    table.is_blank = False
        self.drop_results([(sheet, (row, row, column, column))])

    def insertRows(self, sheet, place, count):
        self.insert(Change(self.sheet(sheet), "rows", True, place, count))

    def insertColumns(self, sheet, place, count):
        self.insert(Change(self.sheet(sheet), "columns", True, place, count))

    def removeRows(self, sheet, place, count):
        self.remove(Change(self.sheet(sheet), "rows", False, place, count))

    def removeColumns(self, sheet, place, count):
        self.remove(Change(self.sheet(sheet), "columns", False, place, count))

    def renameSheet(self, sheet, name):
        sheet = self.sheet(sheet)
        self.check_name(name)
        if any(each is not sheet and each.name.lower() == name.lower() for each in self.sheets):
            raise Refusal("another sheet has the name")
        if sheet.name == name:
            return
        sheet.name = name
        self.drop_results([], places_moved=True)

    def moveSheet(self, sheet, place):
        sheet = self.sheet(sheet)
        order = [each for each in self.sheets if each is not sheet]
        order.insert(place - 1, sheet)
        old = self.sheets
        if order == old:
            return
        for formula in self.all_formulas():
            for each in formula.references():
                if len(each.sheets) == 2:
                    before = set(map(id, self.between(*each.sheets)))
                    self.sheets = order
                    after = set(map(id, self.between(*each.sheets)))
                    self.sheets = old
                    if before != after:
                        raise Refusal("a reference to several sheets would mean other ones")
        first = old.index(self.first_tab)
        self.sheets = order
        if self.first_tab is sheet:
            self.first_tab = order[first]
        self.drop_results([], places_moved=True, order_moved=True)

    @staticmethod
    def check_name(name):
        if not 1 <= len(name) <= 31 or set(name) & set("[]:*?/\\") or name[0] == "'" or name[-1] == "'":
            raise Refusal("a sheet cannot have the name")

    def addSheet(self, name):
        self.check_name(name)
        if any(each.name.lower() == name.lower() for each in self.sheets):
            raise Refusal("another sheet has the name")
        self.sheets.append(Sheet(name))
        self.drop_results([], places_moved=True, order_moved=True, unsure=True)

    def removeSheet(self, sheet):
        sheet = self.sheet(sheet)
        if sheet.state == "visible" and sum(each.state == "visible" for each in self.sheets) == 1:
            raise Refusal("no sheet would be left to see")
        if self.has_macros:
            raise Refusal("a macro may use the sheet")
        names = {id(name) for name in self.names if name.sheet is sheet}
        formulas = [cell.formula for home, _, cell in self.cell_formulas() if home is not sheet]
        formulas += [name.formula for name in self.names if name.sheet is not sheet]
        formulas += self.charts(but=sheet)
        formulas += [column.formula for each in self.sheets if each is not sheet for column in each.column_formulas()]
        formulas += [rule.formula for home, rule in self.rules() if home is not sheet]
        for formula in formulas:
            if (
                any(each.is_on(sheet, self) for each in formula.references())
                or any(seen.sheet is sheet for seen in formula.of(Seen))
                or any(field.table.sheet is sheet for field in formula.tables())
                or any(id(name) in names for name in formula.names())
            ):
                raise Refusal("a formula uses the sheet")
        self.sheets.remove(sheet)
        self.names = [name for name in self.names if name.sheet is not sheet]
        visible = next(each for each in self.sheets if each.state == "visible")
        if self.active is sheet:
            self.active = visible
        if self.first_tab is sheet:
            self.first_tab = visible
        self.drop_results([], places_moved=True, order_moved=True)

    def all_formulas(self):
        yield from (cell.formula for _, _, cell in self.cell_formulas())
        yield from self.other_formulas()

    def other_formulas(self):
        yield from (name.formula for name in self.names)
        yield from self.charts()
        yield from (rule.formula for _, rule in self.rules())
        yield from (column.formula for sheet in self.sheets for column in sheet.column_formulas())

    # Rows and columns

    def insert(self, change):
        self.check_shift(change)
        rules = self.new_rules(change)
        self.move_drawings(change)
        sheet, inside = change.sheet, []
        for table in sheet.tables:
            if change.kind == "columns" and table.area.is_split_by(change):
                inside.append((table, change.place - table.area.places("columns")[0]))
            if change.kind == "rows" and table.area.is_split_by(change):
                table.is_blank = False
        new = getattr(sheet, change.kind).insert(change.place, change.count)
        index = 1 if change.kind == "rows" else 0
        if change.place <= sheet.frozen[index]:
            sheet.frozen[index] += change.count
        for table, position in inside:
            used = {column.name.lower() for column in table.columns}
            numbers = (number for number in range(1, 1000) if f"column{number}" not in used)
            columns = [Column(f"Column{next(numbers)}", each) for each in new]
            table.columns[position:position] = columns
            top = table.area.ends["rows"][0]
            for column in columns:
                place = sheet.columns.place(column.identity)
                sheet.cells[top, column.identity] = Cell(value=column.name, style=sheet.style_for_new(place))
        for owner, formula in rules:
            owner.formula = formula
        self.drop_results([(sheet, self.stripe(change))], places_moved=True, change=change)

    @staticmethod
    def stripe(change):
        ends = change.place, change.place + change.count - 1
        return (*ends, 1, LAST_COLUMN) if change.kind == "rows" else (1, LAST_ROW, *ends)

    def check_shift(self, change):
        """What is refused for rows and columns that come or go."""
        sheet, gone = change.sheet, set()
        if not change.inserts:
            ids = getattr(sheet, change.kind).ids
            gone = set(ids[change.place - 1 : change.place - 1 + change.count])
        index = 0 if change.kind == "rows" else 1
        for cell in sheet.cells.values():
            if cell.array and cell.array.is_split_by(change):
                raise Refusal("an array would be cut")
        for home, key, cell in self.cell_formulas():
            if home is not sheet or key[index] not in gone:
                self.check_formula(cell.formula, change, gone)
        for name in self.names:
            self.check_formula(name.formula, change, gone)
        for formula in self.charts():
            self.check_formula(formula, change, gone)
        if change.inserts:
            return
        if sheet.filter:
            if change.kind == "rows" and sheet.filter.ends["rows"][0] in gone:
                raise Refusal("the filter would lose its headers")
            if sheet.filter.without(change.kind, gone) is None or (change.kind == "columns" and gone & set(sheet.filtered)):
                raise Refusal("the filter would lose a column that it needs")
        for table in sheet.tables:
            if change.kind == "columns":
                if table.area.without("columns", gone) is None:
                    raise Refusal("a table would be lost")
                continue
            top, bottom = table.area.ends["rows"]
            first, last = table.data()
            if top in gone or (table.has_totals and bottom in gone):
                raise Refusal("a table would lose its headers or its totals")
            if all(each in gone for each in sheet.rows.ids[first - 1 : last]):
                raise Refusal("a table would have no rows")

    def check_formula(self, formula, change, gone):
        for each in formula.references():
            if len(each.sheets) == 2:
                if each.is_on(change.sheet, self) and each.area.ends[change.kind][0] is not None:
                    places = each.area.places(change.kind)
                    if change.new_places(*places) != places:
                        raise Refusal("the cells of several sheets would not move together")
            elif each.area.sheet is change.sheet and each.area.without(change.kind, gone) is None:
                raise Refusal("a formula would lose its cells")
        if change.kind == "columns":
            for table, column, _ in formula.tables():
                if table.sheet is change.sheet and column and column.identity in gone:
                    raise Refusal("a formula would lose a column of a table")

    def gone(self, change):
        if change.inserts:
            return set()
        return set(getattr(change.sheet, change.kind).ids[change.place - 1 : change.place - 1 + change.count])

    def new_rules(self, change):
        """The rules and the columns of tables with their new formulas. A column counts as a rule for
        its cells below the header. What goes with its cells needs no formula."""
        found, gone = [], self.gone(change)
        owners = [(home, rule, rule.areas, None) for home, rule in self.rules()]
        for home in self.sheets:
            for table in home.tables:
                first, last = table.data()
                # The first row of data is the one below the header, and it may be a new one.
                top = change.new_place(first - 1) + 1 if home is change.sheet and change.kind == "rows" else None
                for column in table.columns:
                    if column.formula:
                        place = home.columns.place(column.identity)
                        owners.append((home, column, [Area.at(home, first, place, last, place)], top))
        for home, owner, areas, top in owners:
            if home is not change.sheet or any(area.without(change.kind, gone) for area in areas):
                self.check_formula(owner.formula, change, gone)
                found.append((owner, self.new_rule(change, home, areas, owner.formula, top)))
        return found

    def new_rule(self, change, home, areas, formula, top):
        """The formula of a rule for its new first cell, which is in the row top when there is one. Each cell of the rule has to use the same
        cells as before, and one text has to be right for all of them."""
        moves, by_rows, gone = home is change.sheet, change.kind == "rows", self.gone(change)
        along, across = (0, 2) if by_rows else (2, 0)
        boxes = [area.box() for area in areas]
        kept_boxes = [area.box() for area in areas if not moves or area.without(change.kind, gone)]
        cells = {each for box in boxes for each in range(box[along], box[along + 1] + 1)}
        kept = [each for each in cells if not moves or change.new_place(each)]
        start = min(box[along] for box in boxes)
        new_start = top or min(change.new_place(each) if moves else each for each in kept)
        sideways = min(box[across] for box in kept_boxes) - min(box[across] for box in boxes)

        def new_part(part):
            if not isinstance(part, Seen):
                return part
            sheet, row, row_fixed, column, column_fixed = part
            number, fixed = (row, row_fixed) if by_rows else (column, column_fixed)
            ways = set()
            for each in kept:
                old = number if fixed else number + each - start
                new = change.new_place(old) if (sheet or home) is change.sheet else old
                if new is None:
                    raise Refusal("a cell of a rule would lose its cells")
                ways.add(new if fixed else new - (change.new_place(each) if moves else each))
            if len(ways) > 1:
                raise Refusal("the cells of a rule would need different formulas")
            new = ways.pop() + (0 if fixed else new_start)
            if new < 1:
                raise Refusal("the formula would use a cell outside the sheet")
            if by_rows:
                return Seen(sheet, new, row_fixed, column + (0 if column_fixed else sideways), column_fixed)
            return Seen(sheet, row + (0 if row_fixed else sideways), row_fixed, new, column_fixed)

        return Formula(*map(new_part, formula.parts))

    def move_drawings(self, change):
        """A drawing starts and stops in cells. A drawing whose cells all go keeps its size."""
        index = 1 if change.kind == "rows" else 0
        for drawing in change.sheet.drawings:
            if drawing.moves == "absolute":
                continue
            start, stop = drawing.start[index], drawing.stop[index]
            place = change.new_place(start[0])
            new = (place, start[1]) if place else (change.place, 0)
            # One that ends where a row or a column starts is over what is before only.
            at_edge = stop[1] == 0 and stop[0] > start[0]
            last = change.new_place(stop[0] - at_edge)
            if drawing.moves == "oneCell" or (not place and change.new_places(start[0], stop[0] - at_edge) is None):
                end = (new[0] + stop[0] - start[0], stop[1])
            else:
                end = (last + at_edge, stop[1]) if last else (change.place, 0)
            drawing.start[index], drawing.stop[index] = new, end

    def remove(self, change):
        self.check_shift(change)
        sheet, gone, kind = change.sheet, self.gone(change), change.kind
        rules = self.new_rules(change)
        self.drop_results([(sheet, self.stripe(change))], places_moved=True, change=change)
        self.move_drawings(change)
        index = 0 if kind == "rows" else 1
        if change.place <= sheet.frozen[1 - index]:
            sheet.frozen[1 - index] = max(change.place - 1, sheet.frozen[1 - index] - change.count)

        def shrunk(area):
            return area.without(kind, gone) if area.sheet is sheet else area

        for owner, formula in rules:
            owner.formula = formula
        sheet.cells = {key: cell for key, cell in sheet.cells.items() if key[index] not in gone}
        for formula in self.all_formulas():
            formula.replace(lambda part: part.copy(shrunk(part.area) or part.area) if len(part.sheets) < 2 else part)
        for cell in sheet.cells.values():
            if cell.array:
                cell.array = shrunk(cell.array)
        sheet.merged = [new for new in (area.without(kind, gone) for area in sheet.merged) if new]
        sheet.links = [(area.without(kind, gone), target) for area, target in sheet.links if area.without(kind, gone)]
        for rule in sheet.rules:
            rule.areas = [new for new in (area.without(kind, gone) for area in rule.areas) if new]
        sheet.rules = [rule for rule in sheet.rules if rule.areas]
        sheet.comments = {key: text for key, text in sheet.comments.items() if key[index] not in gone}
        if kind == "columns":
            sheet.widths = [(area.without(kind, gone), each) for area, each in sheet.widths if area.without(kind, gone)]
        else:
            sheet.heights = {key: each for key, each in sheet.heights.items() if key not in gone}
        if sheet.filter:
            sheet.filter = sheet.filter.without(kind, gone)
        for table in sheet.tables:
            table.area = table.area.without(kind, gone)
            if kind == "columns":
                table.columns = [column for column in table.columns if column.identity not in gone]
        getattr(sheet, kind).remove(change.place, change.count)
        sheet.merged = [area for area in sheet.merged if not area.is_cell()]

    # Tables

    def addRows(self, table, rows):
        """After the last row of data. What covers all the data grows, and the totals go down.
        The first record of a blank table fills its row."""
        table = self.table(table)
        fills = table.is_blank
        sheet, count = table.sheet, len(rows) - fills
        first, last = table.data()
        left, right = table.area.places("columns")
        below = (last + 1, last + count, left, right)
        needs_room = count > 0 and (table.has_totals or self.is_used(sheet, below))
        change = Change(sheet, "rows", True, last + 1, count)
        if needs_room and any(each is not table and each.area.is_split_by(change) for each in sheet.tables):
            raise Refusal("the table beside would be cut")
        header = first - 1
        covering = []

        def covers(area, top_places):
            top, bottom, start, stop = area.box()
            return bottom == last and top in top_places and left <= start and stop <= right and area.ends["rows"][0] is not None

        for home, key, cell in self.cell_formulas():
            row, column = home.place(key)
            is_inside = home is sheet and first <= row <= last and left <= column <= right
            for each in cell.formula.references():
                if each.is_area and len(each.sheets) < 2 and each.area.sheet is sheet and covers(each.area, (first, header)):
                    if not is_inside or all(fixed[1] for fixed in each.fixed):
                        covering.append(each)
        for formula in self.other_formulas():
            for each in formula.references():
                if each.is_area and len(each.sheets) < 2 and each.area.sheet is sheet and covers(each.area, (first, header)):
                    if all(fixed[1] for fixed in each.fixed):
                        covering.append(each)
        areas = [area for rule in sheet.rules for area in rule.areas if covers(area, (first, header))]
        above = [(sheet.at(last, column), sheet.style_for_new(column)) for column in range(left, right + 1)]
        if needs_room:
            self.insert(change)
        table.is_blank = False
        new = sheet.rows.ids[last - fills : last + count]
        filled = []
        for area in [each.area for each in covering] + areas:
            area.ends["rows"] = area.ends["rows"][0], new[-1]
        if not table.has_totals:
            table.area.ends["rows"] = table.area.ends["rows"][0], new[-1]
        for index, values in enumerate(rows):
            for column, (model, style), value in zip(table.columns, above, values):
                formula = None
                if value is None and column.formula:
                    formula = self.column_formula(table, column, last + 1 - fills + index)
                key = new[index], column.identity
                if model:
                    style = model.style
                elif key in sheet.cells:
                    style = sheet.cells[key].style
                elif value is None and not formula:
                    continue
                sheet.cells[key] = Cell(value=value, formula=formula, style=style)
                sheet.cells[key].column = column if formula else None
                if fills and index == 0 and (value is not None or formula):
                    place = sheet.columns.place(column.identity)
                    filled.append((sheet, (last, last, place, place)))
        self.drop_results(filled + ([(sheet, (last + 1, last + count, left, right))] if count else []))
        self.drop_results([(sheet, (last + 1 - fills, last + count, 1, LAST_COLUMN))], unsure=True)

    @staticmethod
    def column_formula(table, column, row):
        """The formula of the column in one of its rows."""

        def in_row(part):
            if not isinstance(part, Seen):
                return part
            sheet = part.sheet or table.sheet
            place = part.row if part.row_fixed else part.row - table.data()[0] + row
            area = Area.at(sheet, place, part.column, place, part.column)
            signs = (part.column_fixed, part.row_fixed)
            return Reference(area, (signs, signs), [part.sheet] if part.sheet else [])

        return Formula(*(part.copy(part.area.copy()) if isinstance(part, Reference) else in_row(part) for part in column.formula.parts))

    def wrong_columns(self):
        """The cells whose formula is not the one of their column any more. Both followed each edit on their own."""
        for sheet in self.sheets:
            for table in sheet.tables:
                for row in range(table.data()[0], table.data()[1] + 1):
                    for column in table.columns:
                        cell = sheet.cells.get((sheet.rows.ids[row - 1], column.identity))
                        if cell and cell.column is column:
                            own, common = cell.formula.text(self), self.column_formula(table, column, row).text(self)
                            if own != common:
                                yield f"the model: {sheet.name}, row {row}: {own}, and {common} for the column"

    @staticmethod
    def is_used(sheet, box):
        for key, cell in sheet.cells.items():
            row, column = sheet.place(key)
            if (cell.value is not None or cell.formula) and intersect((row, row, column, column), box):
                return True
        areas = sheet.merged + [table.area for table in sheet.tables] + [cell.array for cell in sheet.cells.values() if cell.array]
        if sheet.filter:
            areas.append(sheet.filter)
        return any(intersect(area.box(), box) for area in areas)

    # The results of formulas

    def cells_used_by(self, formula, home, is_exact, names=()):
        """The sheets with the cells that the formula reads. The library takes the whole table for one column."""
        for each in formula.references():
            for sheet in self.between(*each.sheets) if len(each.sheets) == 2 else [each.area.sheet]:
                yield sheet, each.area.box()
        for table, column, _ in formula.tables():
            top, bottom, left, right = table.area.box()
            if column and is_exact:
                left = right = table.sheet.columns.place(column.identity)
            yield table.sheet, (top, bottom, left, right)
        for name in formula.names():
            if name not in names:
                yield from self.cells_used_by(name.formula, home, is_exact, (*names, name))

    def drop_results(self, changes, places_moved=False, order_moved=False, change=None, unsure=False):
        """Note the results that go. A formula with INDIRECT may read any cell. The one with ROW
        reads where a cell is, and ROWS how many there are."""
        formulas = [(home, key, cell) for home, key, cell in self.cell_formulas() if not (cell.must_go and cell.may_go)]
        sure, possible = list(changes), list(changes)
        if unsure or (change and change.inserts):
            sure = []
        exact, all_uses = ({id(cell): list(self.cells_used_by(cell.formula, home, each)) for home, _, cell in formulas} for each in (True, False))
        for home, key, cell in formulas:
            opaque, places = cell.formula.has("INDIRECT("), cell.formula.has("ROW(")
            several = any(len(each.sheets) == 2 for each in cell.formula.references())
            if opaque:
                self.note(home, key, cell, sure if not unsure else None, possible)
            elif places and places_moved:
                self.note(home, key, cell, None, possible)
            elif several and order_moved:
                self.note(home, key, cell, None, possible)
            if change and cell.formula.has("ROW("):
                for each in cell.formula.references():
                    if each.area.sheet is change.sheet and change.kind == "rows":
                        place = each.area.places("rows")[0]
                        if place >= change.place + (change.count if change.inserts else 0):
                            self.note(home, key, cell, sure, possible)
            if change and change.inserts and change.kind == "rows" and cell.formula.has("ROWS("):
                if any(sheet is change.sheet and box[0] < change.place <= box[1] and box[1] < LAST_ROW for sheet, box in exact[id(cell)]):
                    self.note(home, key, cell, sure, possible)
        for changed, flag, uses in ((possible, "may_go", all_uses), (sure, "must_go", exact)):
            pending = list(changed)
            while pending:
                sheet, box = pending.pop()
                for home, key, cell in formulas:
                    if not getattr(cell, flag) and any(each is sheet and intersect(area, box) for each, area in uses[id(cell)]):
                        setattr(cell, flag, True)
                        pending.append((home, self.result_box(home, key, cell)))

    def note(self, home, key, cell, sure, possible):
        box = self.result_box(home, key, cell)
        if sure is not None and not cell.must_go:
            cell.must_go = True
            sure.append((home, box))
        if not cell.may_go:
            cell.may_go = True
            possible.append((home, box))

    @staticmethod
    def result_box(home, key, cell):
        if cell.array:
            return cell.array.box()
        row, column = home.place(key)
        return row, row, column, column
