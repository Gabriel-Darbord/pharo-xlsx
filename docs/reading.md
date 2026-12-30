# Reading

The examples of this page run one after the other. The first one makes the file that
the others read.

```smalltalk
book := XLSXWorkbook new.
sheet := book addSheetNamed: 'Orders'.
sheet addRows: {
	{ 'Product'. 'Price'. 'Date' }.
	{ 'tea'. 3.5. (Date year: 2024 month: 2 day: 29) }.
	{ 'milk'. 2. (Date year: 2024 month: 3 day: 1) } }.
sheet at: 'B4' putFormula: 'SUM(B2:B3)'.
sheet mergeArea: 'A6:C6'.
sheet addTableNamed: 'Orders2024' area: 'A1:C3'.
(book addSheetNamed: 'Empty').
book writeTo: 'orders.xlsx' asFileReference
```

## Open a workbook

```smalltalk
book := XLSXWorkbook fromFile: 'orders.xlsx' asFileReference.
book sheets size. "=> 2"
sheet := book sheetNamed: 'Orders'.
sheet isHidden. "=> false"
```

- `XLSXWorkbook class>>fromBytes:` opens a workbook that is in memory.
- `sheets` has all the sheets with cells, hidden ones too. `allSheets` also has the
  sheets that hold only a chart.
- A sheet is read when you ask for its cells. An error in one sheet does not stop you
  from reading the others.

## Values

```smalltalk
sheet at: 'A2'. "=> 'tea'"
sheet at: 'B2'. "=> 3.5"
sheet at: 'B3'. "=> 2"
(sheet at: 'C2') dayOfMonth. "=> 29"
sheet at: 'A5'. "=> nil"
```

| In the file | In Pharo |
| --- | --- |
| a text | a `String`. The formats of parts of the text are not given |
| a number | an `Integer` when it is written as one, else a `Float` |
| a number with a format of dates | a `DateAndTime`, a `Time` when there is no day, a `Duration` when the format counts hours, such as `[h]:mm` |
| `TRUE`, `FALSE` | `true`, `false` |
| an error, such as `#N/A` | an `XLSXErrorValue` |
| nothing | `nil` |

A cell does not say that it holds a date. The format of the cell decides, as in Excel.
Dates follow the calendar of the workbook, which begins in 1900 or in 1904. In the
calendar of 1900, Excel has a day that never was, the 29 February 1900. The library
knows it, and gives the same dates as Excel from the 1 March 1900. A `DateAndTime` has
the offset zero, because a workbook has no time zone.

A value that the library does not understand is an error, an `XLSXFormatError`. It is
never left out in silence.

## Formulas

```smalltalk
sheet formulaAt: 'B4'. "=> 'SUM(B2:B3)'"
sheet at: 'B4'. "=> nil"
```

The value of a cell with a formula is the last result that the file holds. Here there is
none, because nobody has computed the workbook yet. Excel does it when it opens the file,
and the group [Computation](computing.md) does it in Pharo.

## Cells, styles, names and tables

```smalltalk
cell := sheet cellAt: 'C2'.
cell reference. "=> C2"
cell style numberFormat code. "=> 'yyyy-mm-dd'"
sheet mergedAreas first. "=> A6:C6"
sheet tables first name. "=> 'Orders2024'"
sheet tables first area. "=> A1:C3"
book names isEmpty. "=> true"
```

- `cellAt:` gives `nil` for a cell that the file does not have.
- `XLSXWorkbook>>nameAt:` finds a name that the workbook defines. It has a `formula`,
  and an `area` when it names cells.

## Rows as arrays and dictionaries

```smalltalk
sheet asDictionaries size. "=> 2"
(sheet asDictionaries first) at: 'Product'. "=> 'tea'"
(sheet asArrays at: 3) first. "=> 'milk'"
```

`asDictionaries` takes the keys from the first row with values. Two columns with the same
name, or a value in a column without a name, are errors, because a value would be lost.
Both leave out the rows without any value, such as a row of formulas without results,
except that `asArrays` keeps a row of `nil` between two others.

## Large sheets

`rowsDo:` walks over the rows and does not keep them, so a sheet of a million rows does not
fill the memory:

```smalltalk
book := XLSXWorkbook fromFile: 'orders.xlsx' asFileReference.
total := 0.
book sheets first rowsDo: [ :row |
	row number > 1 ifTrue: [ (row at: 2) ifNotNil: [ :price | total := total + price ] ] ].
total. "=> 5.5"
```

## The inspector

Inspect a workbook, or evaluate it in a Playground, to see a tab with its sheets as
tables. A sheet has the same tab. The table shows the first 10,000 rows and the first 100
columns, and says so when there are more.

## Errors and limits

Every error of the library is an `XLSXError`:

| Error | When |
| --- | --- |
| `XLSXFormatError` | The file is broken, or is not a workbook |
| `XLSXEncryptedFileError` | The file has a password |
| `XLSXDangerousFileError` | The file would fill the memory, a name leaves the archive, or the XML defines entities |
| `XLSXUnsupportedFormatError` | The file is of another kind, such as `.xls` or `.xlsb` |
| `XLSXEditError` | An edit would break the workbook, so it is refused |
| `XLSXValueError` | A value, an address or an argument is not possible |

`XLSXLimits` says how much of a file the library agrees to read. A program that trusts its
files can give other limits:

```smalltalk
limits := XLSXLimits new.
limits maximumPartSize: 4 * 1024 * 1024 * 1024.
book := XLSXWorkbook fromFile: 'orders.xlsx' asFileReference limits: limits
```
