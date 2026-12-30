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

The library does not compute by itself. After an edit, the last results of some formulas may be wrong:
those that read the cell, and those that read these formulas, through names and tables too. The
library removes these results, and asks Excel to compute the workbook when it opens it. So a
program does not read an old result as if it were true. Because of this, Excel may ask to save the
file when you close it.

The group [Computation](computing.md) computes new results in Pharo.

- `SUMIF` and `AVERAGEIF` may read more cells than they name. The library follows these cells too.
- When the library cannot know which cells a formula reads, as with `INDIRECT`, each edit removes
  its result.
- The library stops following the cells of formulas when a workbook has too many long ones. Each edit
  then removes the results of the formulas that are left.
- When rows, columns or sheets move, the results of functions that ask for a place go too, such as `ROW`
  and `SHEET`.
- When a row is hidden or shown again, with its `attributeAt:put:`, the results of `SUBTOTAL` and `AGGREGATE` that
  read it go.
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
merged cells, comments, conditional formats, validations, charts and drawings. New rows are
empty and have no style.

## Columns

```smalltalk
sheet insertColumns: 1 before: 'C'.
sheet at: 'C1' put: 'Tax'.
sheet formulaAt: 'D6'. "=> 'B3*2'"
sheet removeColumn: 'C'.
sheet formulaAt: 'C6'. "=> 'B3*2'"
```

A column has a number or its letters. Columns follow the rules of the rows, and have a few of their own:

- The widths, the hidden columns, the groups and the styles of columns move with their columns. A new column
  between two that share one width in the file has it too. Another new column has the normal width.
- A new column inside a table gets a name, such as `Column1`, and its cell in the header has it too.
- A filter keeps its conditions on the columns that they were on. A column with a condition cannot go.

A range that gets new cells inside it grows. New cells before its first cell or after its last one stay
out, as in Excel. So `SUM(B2:C2)` does not take a new column `D`, even when it comes just before the total:
write the new formula of the total too.

## Sheets

```smalltalk
may := book addSheetNamed: 'May'.
may addRows: #( #( 'Day' 'Sales' ) #( 1 20 ) #( 2 30 ) ).
summary := book addSheetNamed: 'Summary'.
summary at: 'A1' putFormula: 'SUM(May!B2:B3)'.
book renameSheet: may to: 'June''s sales'.
summary formulaAt: 'A1'. "=> 'SUM(''June''''s sales''!B2:B3)'"
book moveSheet: summary to: 1.
book sheets first name. "=> 'Summary'"
book removeSheet: summary.
book sheets size. "=> 2"
```

- `renameSheet:to:` changes the name in the formulas of all the sheets, in names, charts, links, validations and
  pivot tables. A text in a formula stays, and so does a sheet with the same name in another workbook. A
  name that differs only by its capital letters is a new name.
- `moveSheet:to:` counts hidden sheets too. The open tab, the areas to print and the names of one sheet stay
  with their sheets.
- `removeSheet:` removes the comments, the drawings and the names of the sheet too.

## Tables

```smalltalk
sheet := book addSheetNamed: 'Stock'.
sheet addRows: #( #( 'Product' 'Count' ) #( 'tea' 3 ) ).
stock := sheet addTableNamed: 'Stock' area: 'A1:B2'.
sheet at: 'D1' putFormula: 'SUM(Stock[Count])'.
stock addRow: #( 'milk' 5 ).
stock addDictionaries: { { 'Product' -> 'rice'. 'Count' -> 2 } asDictionary }.
stock area asString. "=> 'A1:B4'"
```

A table does not grow when you write below it. `addRow:`, `addRows:` and `addDictionaries:` make it grow:

- The row of the totals moves down, and so does what is below the table when there is no room. The filter
  takes the new rows.
- A column with a formula gives it to the new cells, unless you give a value. The new cells have the styles of
  the last row.
- A reference such as `Stock[Count]` needs no change. A formula, a chart or a rule that uses all the rows of a
  column takes the new ones.
- The formula of a total follows when rows come or go, in its cell and in the table.
- Excel shows one blank row in a table that has no data. The first record goes to this row.
- To add many rows, `addRows:` is much faster than `addRow:` for each.

## When an edit is refused

A change of rows, columns, sheets or tables is refused with an `XLSXEditError` when there is no right answer.
Nothing has changed then, and the workbook can be used as before.

```smalltalk
sheet := book sheetNamed: 'Sales'.
[ sheet removeRow: 3 ] on: XLSXEditError do: [ :error | error messageText ]
```

The formula in `C6` needs the cell `B3`, so row 3 cannot go. A plan says so without trying:

```smalltalk
plan := sheet planToRemoveRowsFrom: 3 to: 3.
plan isPossible. "=> false"
plan := sheet planToInsertColumns: 1 before: 'B'.
plan isPossible. "=> true"
(plan placeOf: 'B6') asString. "=> 'C6'"
plan run.
sheet formulaAt: 'D6'. "=> 'C3*2'"
```

`refusal` gives the reason, or nil. `partNames` gives the parts of the file whose places or names change. These
messages make plans:

- of a sheet: `planToInsertRows:before:`, `planToRemoveRowsFrom:to:`, `planToInsertColumns:before:` and
  `planToRemoveColumnsFrom:to:`;
- of a workbook: `planToRenameSheet:to:`, `planToMoveSheet:to:` and `planToRemoveSheet:`;
- of a table: `planToAddRows:`.

[What is refused](support.md#what-is-refused) has the reasons.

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
