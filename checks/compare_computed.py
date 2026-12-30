"""Compare the results of this library with those of LibreOffice.

    python -I checks/compare_computed.py WRITTEN COMPUTED [KNOWN]

WRITTEN has the workbooks that XLSXInputCheck changed and computed. COMPUTED has the same workbooks after
LibreOffice opened them, computed all formulas again and wrote them. The cells are read from the XML,
so that no other library decides what a number means.

KNOWN is known-computed.tsv, the list of the differences between this library and LibreOffice. A difference
that is not in the list makes the check fail, and so does a line of the list that is no longer true.
"""

import json
import re
import sys
import zipfile
from pathlib import Path

from lxml import etree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from known_results import Known  # noqa: E402

MAIN = "{http://schemas.openxmlformats.org/spreadsheetml/2006/main}"
RELATION = "{http://schemas.openxmlformats.org/officeDocument/2006/relationships}id"
STRICT = b"http://purl.oclc.org/ooxml/spreadsheetml/main", b"http://purl.oclc.org/ooxml/officeDocument/relationships"
CONTROL = "recalculated.xlsx"


class Workbook:
    """The results in a file: the value and the formula of each cell that a formula fills."""

    def __init__(self, path):
        self.archive = zipfile.ZipFile(path)
        self.members = {name.lower(): name for name in self.archive.namelist()}
        self.values, self.formulas = {}, {}
        book = self.target(self.relations(""), kind="officeDocument")
        relations = self.relations(book)
        self.strings = []
        strings = self.target(relations, kind="sharedStrings")
        if strings:
            self.strings = [self.text_of(item) for item in self.root(strings).iter(MAIN + "si")]
        self.names = []
        # LibreOffice may give a sheet another name, so its place counts.
        for number, sheet in enumerate(self.root(book).iter(MAIN + "sheet")):
            self.names.append(sheet.get("name"))
            kind, path = relations[sheet.get(RELATION)]
            if kind == "worksheet":
                self.read_sheet(number, self.root(path))

    def root(self, path):
        text = self.archive.read(self.members[path.lower()])
        text = text.replace(STRICT[0], MAIN[1:-1].encode()).replace(STRICT[1], RELATION[1:-3].encode())
        return etree.fromstring(text, etree.XMLParser(resolve_entities=False, huge_tree=True))

    def relations(self, path):
        folder, _, name = path.rpartition("/")
        found = {}
        for each in self.root(f"{folder}/_rels/{name}.rels".lstrip("/")):
            if not isinstance(each.tag, str) or each.get("TargetMode") == "External":
                continue
            target = each.get("Target")
            parts = [] if target.startswith("/") else folder.split("/")
            for part in target.split("/"):
                parts = parts[:-1] if part == ".." else parts + [part]
            found[each.get("Id")] = each.get("Type").rpartition("/")[2], "/".join(part for part in parts if part not in ("", "."))
        return found

    @staticmethod
    def target(relations, kind):
        return next((path for each, path in relations.values() if each == kind), None)

    @staticmethod
    def text_of(element):
        """The text of a string, without how it is read aloud."""
        return "".join(
            text.text or "" for text in element.iter(MAIN + "t") if text.getparent().tag != MAIN + "rPh"
        )

    def read_sheet(self, sheet, root):
        areas = []
        for cell in root.iter(MAIN + "c"):
            place, formula = cell.get("r"), cell.find(MAIN + "f")
            self.values[sheet, place] = self.value_of(cell)
            if formula is not None:
                self.formulas[sheet, place] = formula.text or f"shared {formula.get('si')}"
                if formula.get("t") in ("array", "dataTable"):
                    areas.append((formula.get("ref"), self.formulas[sheet, place]))
        for area, text in areas:
            for place in places_in(area):
                self.formulas.setdefault((sheet, place), text)

    def value_of(self, cell):
        value, kind = cell.find(MAIN + "v"), cell.get("t", "n")
        if kind == "inlineStr":
            return self.text_of(cell)
        if value is None:
            return None
        text = value.text or ""
        if kind == "s":
            return unescape(self.strings[int(text)])
        if kind == "n":
            return float(text) if text else None
        if kind == "b":
            return text in ("1", "true")
        return Error(text) if kind == "e" else unescape(text)


class Error(str):
    """One like #N/A, which is no text."""

    def __eq__(self, other):
        return isinstance(other, Error) and str(self) == str(other)

    __hash__ = str.__hash__


def unescape(text):
    return re.sub("_x([0-9A-Fa-f]{4})_", lambda found: chr(int(found[1], 16)), text)


def places_in(area):
    first, _, last = area.partition(":")
    (left, top), (right, bottom) = (re.fullmatch("([A-Z]+)([0-9]+)", each).groups() for each in (first, last or first))
    for column in range(number_of(left), number_of(right) + 1):
        for row in range(int(top), int(bottom) + 1):
            yield f"{letters_of(column)}{row}"


def number_of(letters):
    number = 0
    for each in letters:
        number = number * 26 + ord(each) - 64
    return number


def letters_of(number):
    letters = ""
    while number:
        number, rest = divmod(number - 1, 26)
        letters = chr(65 + rest) + letters
    return letters


def same(one, other):
    """The last digits of a number depend on the order of the additions."""
    if type(one) is float and type(other) is float:
        return abs(one - other) <= max(1e-9 * max(abs(one), abs(other)), 1e-12)
    return type(one) is type(other) and one == other


def text_of(value):
    """How the list writes a result."""
    if value is None:
        return "nothing"
    if isinstance(value, bool):
        return str(value).upper()
    if isinstance(value, float):
        return f"{value:.12g}"
    return str(value) if isinstance(value, Error) else json.dumps(value[:200], ensure_ascii=False)


def main():
    written, computed = Path(sys.argv[1]), Path(sys.argv[2])
    known = Known(sys.argv[3] if len(sys.argv) > 3 else None)
    count, equal, explained, bad = 0, 0, 0, 0
    names = sorted(path.name for path in written.glob("*.xls[xm]") if path.name != CONTROL)
    for name in names:
        other = computed / (Path(name).stem + ".xlsx")
        if not other.exists():
            print(f"{name}: LibreOffice wrote nothing")
            bad += 1
            continue
        ours, theirs = Workbook(written / name), Workbook(other)
        for (sheet, place), formula in ours.formulas.items():
            value = ours.values.get((sheet, place))
            if value is None:
                continue  # Not computed: known-results.tsv has the reasons.
            count += 1
            result = theirs.values.get((sheet, place))
            if same(value, result):
                equal += 1
                continue
            line = name, f"{ours.names[sheet]}!{place}", text_of(value), text_of(result)
            if known.explains(*line):
                explained += 1
            else:
                bad += 1
                print("\t".join((*line, formula[:150])))
    for line in known.outdated(names):
        bad += 1
        print("No longer true:", line)
    print(
        f"{len(names)} workbooks, {count} results, {equal} the same in LibreOffice, "
        f"{explained} known differences, {bad} others"
    )
    # Its result in the file is wrong. LibreOffice finds the right one only when it computes again.
    if not (computed / CONTROL).exists() or Workbook(computed / CONTROL).values != {(0, "A1"): 2.0}:
        bad += 1
        print("LibreOffice did not compute the workbooks again")
    return count == 0 or bad > 0


if __name__ == "__main__":
    sys.exit(main())
