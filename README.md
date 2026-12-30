# pharo-xlsx

[![Pharo](https://img.shields.io/badge/Pharo-13--15-%23aac9ff.svg)](https://github.com/pharo-project/pharo)
[![CI](https://github.com/Gabriel-Darbord/pharo-xlsx/actions/workflows/ci.yml/badge.svg?branch=main&event=push)](https://github.com/Gabriel-Darbord/pharo-xlsx/actions/workflows/ci.yml?query=branch%3Amain+event%3Apush)

Excel workbooks in Pharo: read them, change them without losing the rest, and
write new ones. All of it is Pharo code, without any native library.

- **An edit keeps what it does not touch.** Change one cell, and the charts, the
  pictures, the formats, the comments and the macros stay. Their parts of the file
  are written back byte for byte.
- **Formulas stay right.** Add and remove rows and columns, rename and move sheets, add
  rows to a table: the formulas, names, tables and charts follow. When something
  cannot follow, the change is refused and nothing changes.
- **It reads and writes large sheets row by row.** The rows do not stay in memory.
- **It computes the formulas**, when you load the group `Computation`: a program fills in
  a workbook and [reads its total](docs/computing.md). It says which formulas it cannot
  compute, and why.
- **It writes new workbooks** with styles, formats, widths, frozen rows, filters,
  tables, links and formulas.
- **It does not trust a file.** A broken, encrypted or dangerous file ends with an
  `XLSXError` that says what is wrong.

```smalltalk
book := XLSXWorkbook new.
sheet := book addSheetNamed: 'Sales'.
sheet addRows: #( #( 'Product' 'Price' ) #( 'tea' 3.5 ) #( 'milk' 1.2 ) ).
sheet at: 'B4' putFormula: 'SUM(B2:B3)'.
book writeTo: 'sales.xlsx' asFileReference.

book := XLSXWorkbook fromFile: 'sales.xlsx' asFileReference.
sheet := book sheetNamed: 'Sales'.
sheet at: 'B2'. "=> 3.5"
sheet at: 'B2' put: 4.
book writeTo: 'sales.xlsx' asFileReference
```

## Load it

In Pharo 13 or later:

```smalltalk
Metacello new
	baseline: 'XLSX';
	repository: 'github://Gabriel-Darbord/pharo-xlsx:main/src';
	load
```

This loads the group `default`, without the tests. The other groups are:

- `Core`: only the library, without the tables for the inspector. Take it for an
  image without the tools of Pharo.
- `Computation`: `Core` and the computation of formulas. It also loads
  [pharo-spreadsheet-formulas](https://github.com/Gabriel-Darbord/pharo-spreadsheet-formulas).
- `Tests` and `Computation-Tests`: the tests, with what they test.
- `Checks` and `Computation-Checks`: the classes that compare the library with other programs.
- `all`: everything.

## Documentation

- [Reading](docs/reading.md): values, dates, formulas, large sheets, the inspector,
  errors and limits.
- [Editing](docs/editing.md): cells, rows, columns, sheets, tables and
  styles, and when an edit is refused.
- [Computing](docs/computing.md): formulas, what cannot be computed and why, time and
  memory.
- [Writing](docs/writing.md): new workbooks, collections of rows and dictionaries,
  tables, large sheets.
- [What is kept and what is not supported](docs/support.md)
- [Checks](docs/checks.md): how the library is compared with Excel, LibreOffice,
  openpyxl, Apache POI and the schemas of the standard.
- [Changelog](CHANGELOG.md)

## What it does not do

- **The group `default` does not compute formulas.** It gives the last result that the
  file holds. A result that may be wrong after an edit is removed, and Excel computes it
  again when it opens the file.
- **It does not run macros.** It keeps them, and does not know which cells and sheets
  they name.
- **It does not open other workbooks** that a formula names.
- It reads and writes `.xlsx` and `.xlsm` files, not `.xls`, `.xlsb` or `.ods`.
- It does not make charts, pictures, comments or pivot tables. It keeps those of a
  file.

## Other projects

- [Tabular](https://github.com/VincentBlondeau/Tabular) reads and writes tables
  in files of Excel, Word and OpenDocument. Take it when you need the tables of
  `.docx` or `.ods` files, or a simple model of tables that is the same for all of
  them. It keeps the values of the cells only: when it saves a file of Excel that it
  has read, the charts, comments, macros and styles are lost, and most formulas too.
- [gt4excel](https://github.com/feenkcom/gt4excel) shows the cells of a workbook in
  Glamorous Toolkit.
- [Pharo-Spreadsheet](https://github.com/pharo-contributions/Pharo-Spreadsheet) is a widget:
  a grid that a user edits in the image. It is not about files of Excel.
- [openxml-pharo-implementation](https://github.com/sormgabriel/openxml-pharo-implementation)
  is for files of Word.

## Licence

[MIT](LICENSE). The code was written from
[ECMA-376](https://ecma-international.org/publications-and-standards/standards/ecma-376/),
the standard of the format.
