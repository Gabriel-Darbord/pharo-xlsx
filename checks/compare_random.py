"""Compare the workbooks of XLSXRandomWorkbook with what they have to hold.

    python -I compare_random.py FOLDER

FOLDER holds 1.xlsx, 2.xlsx... and beside each a file 1.json, 2.json... that
says its sheets, values, formats, widths, links, tables and merged cells.
openpyxl reads the workbook, and has to find the same and nothing more.
"""

import datetime
import json
import re
import struct
import sys
from collections import Counter
from pathlib import Path

import openpyxl
from openpyxl.cell.cell import MergedCell

EPOCH = datetime.datetime(1899, 12, 30)
ESCAPE = re.compile(r"_x([0-9A-Fa-f]{4})_")


def expected_value(kind, text):
    if kind == "int":
        return int(text)
    if kind == "float":
        return struct.unpack(">d", bytes.fromhex(text))[0]
    if kind == "bool":
        return text == "true"
    if kind == "date":
        return datetime.datetime.fromisoformat(text)
    if kind in ("time", "duration"):
        return datetime.timedelta(seconds=int(text))
    return "=" + text if kind == "formula" else text


def read_value(kind, cell):
    value = cell.value
    if kind in ("time", "duration"):
        if isinstance(value, datetime.time):
            value = datetime.datetime.combine(EPOCH, value) - EPOCH
        elif isinstance(value, datetime.datetime):
            value = value - EPOCH
        elif isinstance(value, (int, float)):
            value = datetime.timedelta(days=value)
        return datetime.timedelta(seconds=round(value.total_seconds()))
    if kind == "string" and value is not None:
        # openpyxl leaves the escapes of the format as they are.
        return ESCAPE.sub(lambda match: chr(int(match[1], 16)), value)
    if kind == "string":
        return ""
    if kind == "float":
        return float(value)
    return value


TYPES = {"formula": "f", "string": "s", "bool": "b", "error": "e", "date": "d"}


def cell_problems(cell, says):
    kind = says["kind"]
    value, wanted = read_value(kind, cell), expected_value(kind, says["value"])
    if value != wanted or type(value) is not type(wanted):
        yield f"{kind} {wanted!r} is read as {value!r}"
    if kind in TYPES and cell.value is not None and cell.data_type != TYPES[kind]:
        yield f"{kind} has the type {cell.data_type}"
    read = {
        "format": cell.number_format,
        "bold": bool(cell.font.b),
        "italic": bool(cell.font.i),
        "fill": cell.fill.fgColor.rgb if cell.fill.fill_type == "solid" else None,
        "size": cell.font.sz,
        "horizontal": cell.alignment.horizontal,
        "border": cell.border.left.style,
    }
    usual = {"bold": False, "italic": False, "fill": None, "size": 11, "horizontal": None, "border": None}
    for key, value in read.items():
        if value != says.get(key, usual.get(key)):
            yield f"{key} {says.get(key, usual.get(key))!r} is read as {value!r}"


def shows_link(cell):
    """openpyxl puts the target of a link in a cell that has no value."""
    link = cell.hyperlink
    return link is not None and cell.value == (link.target or link.location)


def sheet_problems(sheet, says):
    cells = {
        cell.coordinate: cell
        for cell in sheet._cells.values()
        if not isinstance(cell, MergedCell) and cell.value is not None
    }
    wanted = says["cells"]
    for address, each in wanted.items():
        for problem in cell_problems(sheet[address], each):
            yield f"{address}: {problem}"
    for address in cells.keys() - wanted.keys():
        if not shows_link(cells[address]):
            yield f"{address}: not expected"
    links = {}
    for cell in sheet._cells.values():
        if link := cell.hyperlink:
            links[cell.coordinate] = link.target or "#" + link.location
    read = {
        "links": links,
        "widths": {
            letter: column.width for letter, column in sheet.column_dimensions.items() if column.customWidth
        },
        "tables": dict(sheet.tables.items()),
        "merged": [str(area) for area in sheet.merged_cells.ranges],
        "frozen": sheet.freeze_panes,
        "filter": sheet.auto_filter.ref,
    }
    for key, value in read.items():
        if value != says.get(key):
            yield f"{key}: {says.get(key)} is read as {value}"


def main():
    folder = Path(sys.argv[1])
    counts, bad = Counter(), 0
    paths = sorted(folder.glob("*.json"), key=lambda path: int(path.stem))
    for path in paths:
        says = json.loads(path.read_text(encoding="utf-8"))
        workbook = openpyxl.load_workbook(path.with_suffix(".xlsx"))
        problems = []
        if workbook.sheetnames != [sheet["name"] for sheet in says["sheets"]]:
            problems.append(f"the sheets are {workbook.sheetnames}")
        for sheet in says["sheets"]:
            counts.update(cell["kind"] for cell in sheet["cells"].values())
            problems.extend(f"{sheet['name']}!{each}" for each in sheet_problems(workbook[sheet["name"]], sheet))
        bad += bool(problems)
        for each in problems[:10]:
            print(f"{path.stem}.xlsx: {each}")
    print(", ".join(f"{number} {kind}" for kind, number in sorted(counts.items())))
    print(f"{len(paths)} workbooks, {bad} with a difference")
    sys.exit(bad > 0 or not paths)


main()
