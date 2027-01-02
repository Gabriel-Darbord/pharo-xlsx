# Computing

The group `Computation` computes the formulas of a workbook and puts the results in its cells. So a program
can fill in a workbook and read its total, without Excel.

```smalltalk
Metacello new
	baseline: 'XLSX';
	repository: 'github://Gabriel-Darbord/pharo-xlsx:main/src';
	load: 'Computation'
```

The functions come from another project,
[pharo-spreadsheet-formulas](https://github.com/Gabriel-Darbord/pharo-spreadsheet-formulas), at a fixed commit. The
group `default` does not load it.

## Fill in a workbook and read its total

Somebody made this workbook, with its formulas:

```smalltalk
book := XLSXWorkbook new.
sheet := book addSheetNamed: 'Quote'.
sheet addRows: #( #( 'Product' 'Price' 'Count' ) #( 'tea' 3.5 nil ) #( 'milk' 1.2 nil ) ).
sheet at: 'D2' putFormula: 'B2*C2'.
sheet at: 'D3' putFormula: 'B3*C3'.
sheet at: 'D5' putFormula: 'ROUND(SUM(D2:D3),2)'.
sheet at: 'D6' putFormula: 'IF(D5>10,"free delivery","")'.
book writeTo: 'quote.xlsx' asFileReference
```

A program fills it in:

```smalltalk
book := XLSXWorkbook fromFile: 'quote.xlsx' asFileReference.
sheet := book sheetNamed: 'Quote'.
sheet at: 'C2' put: 2.
sheet at: 'C3' put: 5.
sheet at: 'D5'. "=> nil"
book compute.
sheet at: 'D5'. "=> 13"
sheet at: 'D6'. "=> 'free delivery'"
book writeTo: 'quote.xlsx' asFileReference
```

Between the edit and `compute`, the total is `nil`: [an edit removes the results](editing.md#results-of-formulas)
that it may change. The file that is written has the new results. A program that computes nothing, such as openpyxl,
reads them too.

## What is computed

- `compute` computes the formulas that have no result: those that an edit concerns, and new ones. It also computes
  those that depend on the time or on chance, such as `NOW` and `RAND`, and all that reads them. The other results
  stay, and so do their bytes in the file.
- When the file says that its results are old, `compute` computes all the formulas. Programs that change a workbook
  without computing it, such as openpyxl, leave this note for Excel.
- An array formula is computed when one of the cells that it fills has no result.
- A file may have a formula without a result, and old results of the formulas that read it. `compute` computes them all.
- In a wrong file, the area of an array formula may hold another formula. That formula keeps its own result, and is
  computed with the array.
- `computeAll` computes all the formulas, whatever results they have.
- Neither runs by itself: an edit only removes results. Make all your edits, then compute once.

The computation reads shared formulas, array formulas, names, tables, the calendars of 1900 and of 1904, and the rows
that are hidden or that a filter leaves out, for `SUBTOTAL` and `AGGREGATE`.

A formula that reads its own cell is a circle. It is computed only when the workbook allows it, with the number of
turns that the workbook gives.

## What cannot be computed

`compute` answers an `XLSXComputation`, which says which formulas have no result, and why.

```smalltalk
sheet at: 'F2' putFormula: 'PriceOfTheDay("tea")'.
sheet at: 'F3' putFormula: 'F2*2'.
computation := book compute.
computation isComplete. "=> false"
computation computedCount. "=> 0"
missing := computation notComputed.
missing size. "=> 2"
missing first address. "=> 'Quote!F2'"
missing first reason. "=> 'PRICEOFTHEDAY is a macro, or a function that the library does not have'"
missing last address. "=> 'Quote!F3'"
missing last isSource. "=> false"
missing last source. "=> 'Quote!F2'"
sheet at: 'F3'. "=> nil"
```

These formulas have no result, and neither has a formula that reads one of them:

- a call to a macro, or to a function that the library does not have;
- a formula that reads another workbook;
- a circle that the workbook does not allow;
- a data table, which computes a formula for each of its values;
- an array formula of Excel 365 whose result now fills another number of cells;
- an array formula that fills more than a million cells, or whose cells do not begin at the formula;
- a question about the computer or about the look of a cell, such as `CELL("width",A1)`;
- all the formulas of a workbook that computes with the numbers as they are shown.

An unknown function is not `#NAME?` here, because Excel may know it. Also, `IFERROR` does not hide a cell that could not
be computed: this is not an error of the workbook, and Excel would find another result.

`computeAll` removes the stored result of such a formula. `compute` leaves it when no edit concerns it.

When a formula has no result after `compute`, the file asks Excel to compute the workbook when it opens it. When all
have one, the file does not ask, even if it did before.

## What to expect of the results

- Two programs may add numbers in another order, so the last digits of a number may differ.
- Excel has one kind of number. A result such as 13 is an `Integer`, and 3.5 is a `Float`.
- Errors are results too: `1/0` gives the `XLSXErrorValue` `#DIV/0!`. Newer errors that the format cannot hold in a
  cell are written as `#VALUE!`, as Excel does. The formulas that read the cell see `#VALUE!` too, so
  `ERROR.TYPE` does not tell a newer error.
- A text of more than 32,767 characters does not fit in a cell, and gives `#VALUE!`.
- The functions follow the English version of Excel, in formats and in texts that are read as numbers.

The [checks](checks.md#computed-results) compare the results with those of Excel and LibreOffice, and list each
difference with its reason.

## Time and random numbers

`NOW`, `TODAY`, `RAND` and the like ask a host. Give a computation a host whose clock stands still to get the same
results each time, in a test for example:

```smalltalk
sheet at: 'G2' putFormula: 'TODAY()-DATE(2024,1,1)'.
noon := DateAndTime fromString: '2024-02-29T12:00:00+00:00'.
(XLSXComputation ofAll: book)
	host: (SFFixedHost now: noon seed: 1);
	run.
sheet at: 'G2'. "=> 59"
```

`XLSXComputation of:` computes what `compute` does, and `ofAll:` what `computeAll` does.

A date in a text without a year, such as `DATEVALUE("3-Apr")`, is in the year of the host too.

## Large workbooks

The formulas are read once, so the first computation of a workbook takes most of the time. An edit then computes
only the formulas that depend on it. A formula that reads a whole column reads all of it again when one of its cells changes.

This is one run for a workbook of 100,000 rows with two formulas each, a `SUM` and a `SUMIF` over all the rows, on a
recent laptop with Pharo 14:

| | Time | Growth of the image |
| --- | --- | --- |
| Open the workbook, and compute its 200,002 formulas | 8.6 s | 184 MB |
| Change one cell and compute: 4 formulas, and the list of who reads what is made | 1.3 s | 50 MB |
| Change another cell and compute: 4 formulas | 0.1 s | 0 MB |
| Write the file | 5.2 s | 16 MB |

Computing keeps all the cells in memory. Rows that are written [one by one](writing.md) are never in memory, so the
formulas of such a sheet are computed only after the file is opened again.
