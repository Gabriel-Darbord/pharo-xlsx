# Editing

An edit changes the parts of the file that it concerns, and only there. All the other parts
are written back byte for byte. [What is kept](support.md) says it part by part.

The first example makes the file that the others change.

```smalltalk
book := XLSXWorkbook new.
sheet := book addSheetNamed: 'Sales'.
sheet addRows: #( #( 'Product' 'Price' ) #( 'tea' 3.5 ) #( 'milk' 1.2 ) #( 'rice' 2 ) ).
sheet at: 'B6' putFormula: 'SUM(B2:B4)'.
sheet at: 'C6' putFormula: 'B3*2'.
book writeTo: 'sales.xlsx' asFileReference
```

## Cells

```smalltalk
book := XLSXWorkbook fromFile: 'sales.xlsx' asFileReference.
sheet := book sheetNamed: 'Sales'.
sheet at: 'B2' put: 4.
sheet at: 'A5' put: 'since'.
sheet at: 'B5' put: Date today.
sheet at: 'D6' putFormula: 'IF(B6>10,"many","few")'.
sheet clearAt: 'A5'.
book writeTo: 'sales.xlsx' asFileReference
```

- `at:put:` takes a number, a string, a boolean, a `Date`, a `DateAndTime`, a `Time`, a
  `Duration`, an `XLSXErrorValue`, an `XLSXFormula` or `nil`. Any other object is an
  `XLSXValueError`.
- The cell keeps its style. A date in a cell without a format of dates gets one, because it
  would show as a number. A number in a cell with a format of dates shows as a date.
- A string stays a string, even when it begins with `=`. A formula goes in with
  `at:putFormula:`.
- A formula is written as in the file: English names of functions, and commas between the
  arguments. The newest functions of Excel need their prefix, such as `_xlfn.XLOOKUP`.
- `writeTo:` may write to the file that the workbook comes from. The file is replaced only
  when all of the new one is written.

## Results of formulas

The library does not compute. After an edit, the last results of some formulas may be wrong:
those that read the cell, and those that read these formulas, through names and tables too. The
library removes these results, and asks Excel to compute the workbook when it opens it. So a
program does not read an old result as if it were true. Because of this, Excel may ask to save the
file when you close it.

- `SUMIF` and `AVERAGEIF` may read more cells than they name. The library follows these cells too.
- When the library cannot know which cells a formula reads, as with `INDIRECT`, each edit removes
  its result.
- The library stops following the cells of formulas when a workbook has too many long ones. Each edit
  then removes the results of the formulas that are left.
- A function of a macro may read cells that its formula does not name. The library cannot see this,
  and keeps the result.

```smalltalk
sheet at: 'B3' put: 1.5.
sheet at: 'C6'. "=> nil"
```

## Rows

```smalltalk
sheet insertRows: 2 before: 3.
sheet formulaAt: 'B8'. "=> 'SUM(B2:B6)'"
sheet at: 'A5'. "=> 'milk'"
sheet copyStyleFrom: 'B2' to: 'B3:B4'.
sheet removeRowsFrom: 3 to: 4.
sheet formulaAt: 'B6'. "=> 'SUM(B2:B4)'"
```

What is below moves, and all that names a cell follows: formulas of every sheet, names, tables,
merged cells, links, comments, conditional formats, validations, charts and drawings. New rows are
empty and have no style.

A change is refused with an `XLSXEditError`, and nothing changes, when there is no right answer:

```smalltalk
[ sheet removeRow: 3 ] on: XLSXEditError do: [ :error | error messageText ]
```

The formula in `C6` needs the cell `B3`, so row 3 cannot go. These changes are refused:

- A formula, a name or a chart would lose the cells that it names. Excel would write `#REF!`.
- The rows cross an array formula, a data table or a pivot table, or hold the headers of a table
  or of a filter.
- A formula names the same cells of several sheets, and the change would make it wrong.
- The sheet has something whose places the library does not know how to move.

The texts inside a formula do not follow. `INDIRECT("A5")` names the same address after the
change, as in Excel.

## Sheets

```smalltalk
notes := book addSheetNamed: 'Notes'.
notes at: 'A1' put: 'Prices of May'.
book removeSheet: notes.
book sheets size. "=> 1"
```

`removeSheet:` removes the comments, the drawings and the names of the sheet too. It is refused when
another sheet uses the sheet, when it is the last one that can be seen, and in a workbook with
macros, because a macro may name it.

## Styles

A style does not change. It answers another one:

```smalltalk
style := (sheet styleAt: 'B2') withBold withNumberFormat: '#,##0.00'.
sheet styleAt: 'B2' put: style.
sheet copyStyleFrom: 'B2' to: 'B3:B5'.
(sheet styleAt: 'B4') numberFormat code. "=> '#,##0.00'"
```

- Numbers and dates: `withNumberFormat:`, with a format as Excel writes it.
- Font: `withBold`, `withItalic`, `withUnderline`, `withFontName:`, `withFontSize:`,
  `withFontColor:`.
- Cell: `withFillColor:`, `withBorder:`, `withBorder:color:`, `withHorizontalAlignment:`,
  `withVerticalAlignment:`, `withWrappedText`.

Colours are the `Color` of Pharo. The style keeps all that you do not change.
