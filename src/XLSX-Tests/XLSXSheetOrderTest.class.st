"
I test that a sheet gets another place among the tabs, and that what the workbook counts by place stays with its sheet.
"
Class {
	#name : 'XLSXSheetOrderTest',
	#superclass : 'XLSXTestCase',
	#category : 'XLSX-Tests-Tests',
	#package : 'XLSX-Tests',
	#tag : 'Tests'
}

{ #category : 'support' }
XLSXSheetOrderTest >> fixture [

	^ XLSXBookFixture new
		  sheet: 'A' with: '<sheetData/>';
		  sheet: 'B' attributes: 'state="hidden"' with: '<sheetData/>';
		  sheet: 'C' with: '<sheetData/>';
		  sheet: 'D' with: '<sheetData/>'
]

{ #category : 'support' }
XLSXSheetOrderTest >> orderOf: aWorkbook [

	^ String streamContents: [ :stream | aWorkbook sheets do: [ :each | stream << each name ] ]
]

{ #category : 'tests' }
XLSXSheetOrderTest >> testBadPositions [

	| book |
	book := self fixture workbook.
	#( 0 5 nil 1.5 ) do: [ :each | self should: [ book moveSheet: book sheets first to: each ] raise: XLSXValueError ].
	self should: [ book moveSheet: self newSheet to: 1 ] raise: XLSXValueError
]

{ #category : 'tests' }
XLSXSheetOrderTest >> testMoveSheet [
	"Each sheet keeps its element, its number and its part."

	#( #( 1 4 'BCDA' ) #( 4 1 'DABC' ) #( 2 3 'ACBD' ) #( 3 2 'ACBD' ) #( 1 2 'BACD' ) #( 3 3 'ABCD' ) ) do: [ :each |
			| book sheet old |
			book := self fixture workbook.
			sheet := book sheets at: each first.
			old := Dictionary new.
			book sheets do: [ :one |
					old at: one name put: {
							one identifier.
							one state.
							one part name } ].
			book moveSheet: sheet to: each second.
			self assert: (book sheets at: each second) identicalTo: sheet.
			self assert: (self orderOf: book) equals: each third.
			book := self reread: book.
			self assert: (self orderOf: book) equals: each third.
			book sheets do: [ :one |
					self
						assert: {
								one identifier.
								one state.
								one part name }
						equals: (old at: one name) ] ]
]

{ #category : 'tests' }
XLSXSheetOrderTest >> testMoveThatChangesNothing [

	| book before |
	book := XLSXBookFixture new
		        rows: '<row r="1"><c r="A1"><f>SHEET()</f><v>1</v></c></row>';
		        rows: '';
		        workbook.
	before := book bytes.
	self assertEmpty: (book planToMoveSheet: book sheets first to: 1) partNames.
	book moveSheet: book sheets first to: 1.
	self assert: book bytes equals: before
]

{ #category : 'tests' }
XLSXSheetOrderTest >> testNamesOfOneSheet [
	"A name that belongs to one sheet says which one by its place."

	| book |
	book := self fixture
		        epilogue:
			        '<definedNames><definedName name="_xlnm.Print_Area" localSheetId="0">A!$A$1:$B$2</definedName><definedName name="_xlnm.Print_Titles" localSheetId="3">D!$1:$1</definedName><definedName name="rate" localSheetId="0">1</definedName><definedName name="rate" localSheetId="2">2</definedName><definedName name="rate">3</definedName></definedNames>';
		        workbook.
	book moveSheet: book sheets first to: 3.
	book := self reread: book.
	self assert: (self orderOf: book) equals: 'BCAD'.
	self
		assert: (book names collect: [ :each | each sheet ifNotNil: [ :sheet | sheet name ] ] as: Array)
		equals: #( 'A' 'D' 'A' 'C' nil )
]

{ #category : 'tests' }
XLSXSheetOrderTest >> testOpenTab [
	"The same sheet stays open. The first tab on the screen is the same one too, unless it is the one that goes."

	#( #( 1 4 0 0 3 0 ) #( 1 4 2 1 1 0 ) #( 4 1 3 2 0 3 ) #( 3 2 0 0 0 0 ) ) do: [ :each |
			| book view |
			book := self fixture
				        prologue: ('<bookViews><workbookView firstSheet="{2}" activeTab="{1}"/></bookViews>' format: {
								         (each at: 3).
								         (each at: 4) });
				        workbook.
			book moveSheet: (book sheets at: each first) to: each second.
			view := ((self reread: book) document root elementsAt: #bookViews named: #workbookView) first.
			self assert: (view integerAt: #activeTab) equals: (each at: 5).
			self assert: (view integerAt: #firstSheet) equals: (each at: 6) ]
]

{ #category : 'tests' }
XLSXSheetOrderTest >> testOpenTabWithoutAView [
	"A workbook without a view opens its first sheet."

	| book |
	book := self fixture workbook.
	book moveSheet: book sheets first to: 3.
	self assert:
		((self textOf: 'xl/workbook.xml' in: book) includesSubstring: '<bookViews><workbookView activeTab="2"/></bookViews><sheets>')
]

{ #category : 'tests' }
XLSXSheetOrderTest >> testResultsThatDependOnTheOrderAreRemoved [

	| book |
	book := XLSXBookFixture new
		        rows:
			        '<row r="1"><c r="A1"><f>Sheet2!A1</f><v>1</v></c><c r="B1"><f>SHEET()</f><v>1</v></c><c r="C1"><f>SUM(Sheet2:Sheet3!A1)</f><v>1</v></c><c r="D1"><f>C1</f><v>1</v></c></row>';
		        rows: '<row r="1"><c r="A1"><v>1</v></c></row>';
		        rows: '<row r="1"><c r="A1"><v>1</v></c></row>';
		        workbook.
	book sheets first insertRows: 1 before: 2.
	self assert: (book sheets first at: 'C1') equals: 1.
	book moveSheet: book sheets third to: 2.
	book := self reread: book.
	self assert: (book sheets first rows first cells collect: [ :each | each value ] as: Array) equals: #( 1 nil nil nil ).
	self assert: (book sheets first formulaAt: 'C1') equals: 'SUM(Sheet3:Sheet2!A1)'
]

{ #category : 'tests' }
XLSXSheetOrderTest >> testSheetsBetweenTwoOthers [
	"A formula with B:C takes the two and what is between them."

	| book |
	book := self fixture workbook.
	book sheets first at: 'A1' putFormula: 'SUM(B:C!A1)'.
	self assertRefused: [ book moveSheet: book sheets first to: 2 ] in: book because: 'uses all the sheets between two others'.
	self assertRefused: [ book moveSheet: book sheets second to: 4 ] in: book because: 'B:C!A1'.
	self assertRefused: [ book moveSheet: book sheets fourth to: 3 ] in: book because: 'A1'.
	book moveSheet: book sheets fourth to: 2.
	book moveSheet: book sheets first to: 4.
	self assert: (self orderOf: book) equals: 'DBCA'.
	self assert: ((self reread: book) sheets last formulaAt: 'A1') equals: 'SUM(B:C!A1)'
]
