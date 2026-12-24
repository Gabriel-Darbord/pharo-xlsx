"
I test the tables that the inspector shows for a workbook and its sheets.
"
Class {
	#name : 'XLSXInspectorTest',
	#superclass : 'XLSXTestCase',
	#category : 'XLSX-Tests-Tests',
	#package : 'XLSX-Tests',
	#tag : 'Tests'
}

{ #category : 'tests' }
XLSXInspectorTest >> testCells [

	| sheet table |
	sheet := self newSheet.
	sheet
		at: 'A1' put: 'tea';
		at: 'B1' put: 2.5;
		at: 'D3' put: (Date year: 2024 month: 2 day: 29);
		at: 'A3' put: 'B1*2' asXLSXFormula.
	table := (self rereadSheet: sheet) inspectionCells: SpPresenter new.
	self assert: (table columns collect: [ :each | each title ] as: Array) equals: #( '' 'A' 'B' 'C' 'D' ).
	self assert: (self textsOf: table at: 1) equals: #( '1' 'tea' '2.5' '' '' ).
	self assert: (self textsOf: table at: 2) equals: #( '3' '=B1*2' '' '' '2024-02-29' )
]

{ #category : 'tests' }
XLSXInspectorTest >> testLargeSheetShowsItsFirstRows [

	| sheet table |
	sheet := self newSheet.
	sheet writeRowsWith: [ :rows | 1 to: XLSXSheetTable maximumRows + 1 do: [ :each | rows nextPut: { each } ] ].
	table := XLSXSheetTable on: (self rereadSheet: sheet).
	self assert: table rows size equals: XLSXSheetTable maximumRows.
	self assert: table hasMoreRows.
	self assert: (table note includesSubstring: 'first')
]

{ #category : 'tests' }
XLSXInspectorTest >> testSheetWithoutRows [

	| sheet |
	sheet := self newSheet.
	self assert: (sheet inspectionCells: SpPresenter new) columns size equals: 1.
	sheet writeRowsWith: [ :rows | rows nextPut: #( 1 ) ].
	self assert: ((sheet inspectionCells: SpPresenter new) label includesSubstring: 'when the workbook is written')
]

{ #category : 'tests' }
XLSXInspectorTest >> testSheetsArePages [

	| book notebook |
	book := XLSXWorkbook new.
	(book addSheetNamed: 'One') at: 'A1' put: 1.
	book addSheetNamed: 'Two'.
	notebook := book inspectionSheets: SpPresenter new.
	self assert: (notebook pages collect: [ :each | each title ] as: Array) equals: #( 'One' 'Two' ).
	self assert: (self textsOf: notebook pages first retrievePresenter at: 1) equals: #( '1' '1' )
]

{ #category : 'tests' }
XLSXInspectorTest >> testWideSheetShowsItsFirstColumns [

	| sheet table |
	sheet := self newSheet.
	sheet at: 'XFD1' put: 1.
	table := XLSXSheetTable on: sheet.
	self assert: table numberOfColumns equals: XLSXSheetTable maximumColumns.
	self assert: (table note includesSubstring: '16384')
]

{ #category : 'private' }
XLSXInspectorTest >> textsOf: aTable at: aRow [
	"What the columns show for one item."

	^ aTable columns collect: [ :each | each readObject: (aTable items at: aRow) ] as: Array
]
