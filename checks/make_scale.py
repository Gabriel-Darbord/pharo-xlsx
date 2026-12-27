"""Make sheets that take long to edit when a program looks at each cell or each pair of areas.

    python -I make_scale.py FOLDER

XLSXScaleCheck edits them, and measures the time and the memory. The names have the size:

- arrays-N.xlsx has N array formulas. Each one covers N + 1 rows, so that each crosses all the others.
- references-N.xlsx has one formula with N references.
- huge-N.xlsx has N array formulas that each cover all the cells of the sheet, 17 billion of them.
- invalid-N.xlsx has N array formulas that cover cells after the last column and the last row.
"""

import sys
import zipfile
from pathlib import Path

ARRAYS = (1000, 2000, 4000, 8000, 16000)
REFERENCES = (1250, 2500, 5000, 10000)
MAIN = "http://schemas.openxmlformats.org/spreadsheetml/2006/main"
RELATIONS = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
PACKAGE = "http://schemas.openxmlformats.org/package/2006"
TYPE = "application/vnd.openxmlformats-officedocument.spreadsheetml"
PARTS = {
    "[Content_Types].xml": f'<Types xmlns="{PACKAGE}/content-types">'
    '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
    f'<Override PartName="/xl/workbook.xml" ContentType="{TYPE}.sheet.main+xml"/>'
    f'<Override PartName="/xl/worksheets/sheet1.xml" ContentType="{TYPE}.worksheet+xml"/></Types>',
    "_rels/.rels": f'<Relationships xmlns="{PACKAGE}/relationships">'
    f'<Relationship Id="rId1" Type="{RELATIONS}/officeDocument" Target="xl/workbook.xml"/></Relationships>',
    "xl/workbook.xml": f'<workbook xmlns="{MAIN}" xmlns:r="{RELATIONS}">'
    '<sheets><sheet name="Data" sheetId="1" r:id="rId1"/></sheets></workbook>',
    "xl/_rels/workbook.xml.rels": f'<Relationships xmlns="{PACKAGE}/relationships">'
    f'<Relationship Id="rId1" Type="{RELATIONS}/worksheet" Target="worksheets/sheet1.xml"/></Relationships>',
}


def write(path, rows):
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as archive:
        for name, text in PARTS.items():
            archive.writestr(name, text)
        sheet = f'<worksheet xmlns="{MAIN}"><sheetData>{"".join(rows)}</sheetData></worksheet>'
        archive.writestr("xl/worksheets/sheet1.xml", sheet)


def arrays(count, area):
    for row in range(1, count + 1):
        formula = f'<c r="C{row}"><f t="array" ref="{area(row)}">$A$1*2</f><v>2</v></c>'
        yield f'<row r="{row}"><c r="A{row}"><v>1</v></c>{formula}</row>'


def references(count):
    formula = "+".join(f"A{row}" for row in range(1, count + 1))
    for row in range(1, count + 1):
        cell = f'<c r="C1"><f>{formula}</f><v>{count}</v></c>' if row == 1 else ""
        yield f'<row r="{row}"><c r="A{row}"><v>1</v></c>{cell}</row>'


def main():
    folder = Path(sys.argv[1])
    folder.mkdir(parents=True, exist_ok=True)
    for count in ARRAYS:
        write(folder / f"arrays-{count}.xlsx", arrays(count, lambda row: f"C{row}:C{row + count}"))
    for count in REFERENCES:
        write(folder / f"references-{count}.xlsx", references(count))
    write(folder / "huge-1000.xlsx", arrays(1000, lambda row: f"C{row}:XFD1048576"))
    write(folder / "invalid-1000.xlsx", arrays(1000, lambda row: f"C{row}:XFE1048577"))


if __name__ == "__main__":
    main()
