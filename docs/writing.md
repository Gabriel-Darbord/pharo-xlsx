# Writing

## A new workbook

```smalltalk
book := XLSXWorkbook new.
sheet := book addSheetNamed: 'People'.
sheet at: 'A1' put: 'Name'.
sheet at: 'B1' put: 'Born'.
sheet at: 'A2' put: 'Grace'.
sheet at: 'B2' put: (Date year: 1906 month: 12 day: 9).
sheet at: 'C2' putFormula: 'YEAR(B2)'.
book writeTo: 'people.xlsx' asFileReference
```

A new workbook has no sheet, and needs one before it is written. All that
[Editing](editing.md) says of cells, rows and styles is true here too.

`XLSXWorkbook>>bytes` gives the file as bytes, for a server for example.

## Collections

```smalltalk
sheet := book addSheetNamed: 'Rows'.
sheet addRow: #( 'Name' 'City' ).
sheet addRows: #( #( 'Ada' 'London' ) #( 'Alan' nil ) ).
sheet asArrays. "=> #(#('Name' 'City') #('Ada' 'London') #('Alan' nil))"
```

```smalltalk
sheet := book addSheetNamed: 'Dictionaries'.
sheet addDictionaries: {
	{ #name -> 'Ada'. #city -> 'London' } asOrderedDictionary.
	{ #name -> 'Alan'. #age -> 41 } asOrderedDictionary }.
sheet asArrays first. "=> #('name' 'city' 'age')"
(sheet asDictionaries second) at: 'age'. "=> 41"
```

- `addRow:` and `addRows:` put the values after the last row with a value. A `nil` leaves its
  cell empty.
- `addDictionaries:` writes the keys in the first row of an empty sheet. In a sheet with rows, the
  first row says which column each key has. An unknown key is an error, and nothing is added.
- `asArrays` and `asDictionaries` read them back. The keys are strings then.

## The look of a sheet

```smalltalk
sheet := book addSheetNamed: 'Look'.
sheet addRows: #( #( 'Product' 'Price' ) #( 'tea' 3.5 ) #( 'milk' 1.2 ) ).
sheet widthOfColumn: 'A' put: 24.
sheet freezeRows: 1 columns: 0.
sheet filterArea: 'A1:B3'.
sheet linkAt: 'A2' put: 'https://example.org/tea'.
sheet linkAt: 'A3' put: '#People!A1'.
sheet at: 'A5' put: 'Prices without tax'.
sheet mergeArea: 'A5:B5'.
sheet styleAt: 'A1' put: ((book styles at: 0) withBold withFillColor: Color yellow).
sheet copyStyleFrom: 'A1' to: 'B1'
```

- A width is about a number of digits.
- `freezeRows:columns:` keeps the first rows and columns on the screen. Zero for both lets all of
  them move again.
- A filter shows its buttons and hides no row. A filter that already hides rows is not changed,
  because only Excel can say which rows would come back.
- A link goes to an address, or with `#` to a place in the workbook. A `nil` removes it.
- Cells with values cannot be merged into one, because Excel would show only the first value.
- `book styles at: 0` is the usual style of the workbook.

## Tables

```smalltalk
sheet := book addSheetNamed: 'Table'.
sheet addRows: #( #( 'Product' 'Price' ) #( 'tea' 3.5 ) #( 'milk' 1.2 ) ).
table := sheet addTableNamed: 'Prices' area: 'A1:B3'.
sheet at: 'D1' putFormula: 'SUM(Prices[Price])'.
table columnNames. "=> #('Product' 'Price')"
```

The first row of the area holds the headers: strings that are all different. A table does not grow
by itself when you add a row under it.

## Large sheets

`writeRowsWith:` makes the rows while the workbook is written, so they never fill the memory:

```smalltalk
book := XLSXWorkbook new.
sheet := book addSheetNamed: 'Large'.
sheet freezeRows: 1 columns: 0.
bold := (book styles at: 0) withBold.
price := (book styles at: 0) withNumberFormat: '0.00'.
sheet writeRowsWith: [ :rows |
	rows styles: { bold. bold }.
	rows nextPut: #( 'Number' 'Price' ).
	rows styles: { nil. price }.
	1 to: 1000 do: [ :each | rows nextPut: { each. each / 8 } ].
	rows skip: 1.
	rows nextPut: { 'Total'. 'SUM(B2:B1001)' asXLSXFormula } ].
book writeTo: 'large.xlsx' asFileReference
```

- The rows go from top to bottom, and a row that is written does not change.
- The block runs each time the workbook is written.
- The cells of this sheet can be read only after the file is opened again. Until then, reading them,
  moving rows or making a table on this sheet is an error.
- The sheet must be empty before. Widths, frozen rows, filters and links work as in other sheets.

Read a large sheet with [`rowsDo:`](reading.md#large-sheets).
