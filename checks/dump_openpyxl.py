"""Write what openpyxl reads in workbooks as lines of text.

    python -I checks/dump_openpyxl.py FOLDER DUMPS

The lines are those of the class XLSXDump of the package XLSX-Checks, so that
compare_dumps.py can compare the two readings.
"""

import datetime
import struct
import sys
import warnings
from pathlib import Path

import openpyxl
from openpyxl.worksheet.formula import ArrayFormula, DataTableFormula

EPOCH = datetime.datetime(1901, 1, 1)
MILLISECOND = datetime.timedelta(milliseconds=1)


def field(text):
    out = []
    for character in str(text):
        code = ord(character)
        if code < 32 or code == 92 or 127 <= code <= 160 or 0xD800 <= code <= 0xDFFF:
            out.append(f"\\x{code:04x}")
        else:
            out.append(character)
    return "".join(out)


def kind_and_text(value, is_error):
    if value is None:
        return "none", ""
    if is_error:
        return "error", value
    if isinstance(value, bool):
        return "boolean", str(value).lower()
    if isinstance(value, int):
        return "integer", value
    if isinstance(value, float):
        return "float", struct.pack(">d", value).hex()
    if isinstance(value, datetime.datetime):
        return "date", (value - EPOCH) // MILLISECOND
    if isinstance(value, datetime.date):
        whole = datetime.datetime(value.year, value.month, value.day)
        return "date", (whole - EPOCH) // MILLISECOND
    if isinstance(value, datetime.time):
        since = datetime.timedelta(
            hours=value.hour, minutes=value.minute, seconds=value.second, microseconds=value.microsecond
        )
        return "time", since // MILLISECOND
    if isinstance(value, datetime.timedelta):
        return "duration", value // MILLISECOND
    if len(value) > 32767:
        return "string", f"{len(value)} characters from {value[:50]}"
    return "string", value


def formula_of(value):
    if isinstance(value, ArrayFormula):
        text = value.text or ""
        return text if text.startswith("=") else "=" + text
    if isinstance(value, DataTableFormula):
        return "="
    return value


def dump(path, out):
    def line(*fields):
        out.write("\t".join(field(each) for each in fields) + "\n")

    try:
        formulas = openpyxl.load_workbook(path)
        values = openpyxl.load_workbook(path, data_only=True)
    except Exception as error:
        line("E", type(error).__name__, str(error)[:200])
        return
    for name in formulas.defined_names.values():
        line("N", "", name.name, name.value or "")
    for sheet in formulas.worksheets:
        for name in sheet.defined_names.values():
            line("N", sheet.title, name.name, name.value or "")
    for sheet, results in zip(formulas.worksheets, values.worksheets):
        line("S", sheet.title, sheet.sheet_state)
        for coordinates in sorted(sheet._cells):
            cell = sheet._cells[coordinates]
            result = results._cells.get(coordinates)
            has_formula = cell.data_type == "f"
            if result is None or (cell.value is None and not has_formula):
                continue
            kind, text = kind_and_text(result.value, result.data_type == "e")
            line(
                "C",
                cell.coordinate,
                kind,
                text,
                cell.number_format,
                formula_of(cell.value) if has_formula else "",
            )
        line("M", " ".join(sorted(str(area) for area in sheet.merged_cells.ranges)))


def main():
    folder, dumps = Path(sys.argv[1]), Path(sys.argv[2])
    dumps.mkdir(parents=True, exist_ok=True)
    warnings.simplefilter("ignore")
    for path in sorted(folder.iterdir()):
        if path.suffix in (".xlsx", ".xlsm"):
            with open(dumps / (path.name + ".txt"), "w", encoding="utf-8") as out:
                dump(path, out)


if __name__ == "__main__":
    main()
