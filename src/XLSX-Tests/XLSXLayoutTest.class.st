"
I test what a sheet has around its cells: widths, frozen rows, filters, links, merged cells and new tables.
"
Class {
	#name : 'XLSXLayoutTest',
	#superclass : 'XLSXTestCase',
	#category : 'XLSX-Tests-Tests',
	#package : 'XLSX-Tests',
	#tag : 'Tests'
}

{ #category : 'private' }
XLSXLayoutTest >> sheetForTables [

	^ self newSheet
		  addRows: #( #( 'Name' 'Price' ) #( 'tea' 3 ) #( 'milk' 2 ) );
		  yourself
]

{ #category : 'tests' }
XLSXLayoutTest >> testBadAreasOfTables [

	| sheet |
	sheet := self sheetForTables.
	self should: [ sheet addTableNamed: 'Sales' area: 'A1:B1' ] raise: XLSXEditError.
	self
		should: [ sheet addTableNamed: 'Sales' area: 'A2:B3' ]
		raise: XLSXEditError
		whoseDescriptionIncludes: 'the header at B2'
		description: 'A number is no header'.
	sheet at: 'B1' put: 'name'.
	self should: [ sheet addTableNamed: 'Sales' area: 'A1:B3' ] raise: XLSXEditError.
	sheet at: 'B1' put: 'Price'.
	sheet filterArea: 'A1:B3'.
	self should: [ sheet addTableNamed: 'Sales' area: 'A1:B3' ] raise: XLSXEditError.
	self assertEmpty: sheet tables
]

{ #category : 'tests' }
XLSXLayoutTest >> testBadFreeze [

	self should: [ self newSheet freezeRows: -1 columns: 0 ] raise: XLSXValueError.
	self should: [ self newSheet freezeRows: 0 columns: 16384 ] raise: XLSXValueError
]

{ #category : 'tests' }
XLSXLayoutTest >> testBadLinks [

	| sheet |
	sheet := self newSheet.
	#( '' '#' 'https://example.org/a b' 'https://example.org/<x>' ) do: [ :each |
		self should: [ sheet linkAt: 'A1' put: each ] raise: XLSXValueError ].
	self assert: (sheet linkAt: 'A1') isNil
]

{ #category : 'tests' }
XLSXLayoutTest >> testBadNamesOfTables [

	| sheet |
	sheet := self sheetForTables.
	#( '' 'A1' 'R1C1' 'r' 'C' 'two words' '1st' 'a-b' ) do: [ :each |
		self should: [ sheet addTableNamed: each area: 'A1:B3' ] raise: XLSXEditError ].
	self assertEmpty: sheet tables.
	sheet addTableNamed: 'Sales' area: 'A1:A3'.
	self
		should: [ sheet addTableNamed: 'SALES' area: 'B1:B3' ]
		raise: XLSXEditError
		whoseDescriptionIncludes: 'another table'
		description: 'The case does not count'
]

{ #category : 'tests' }
XLSXLayoutTest >> testBadWidths [

	| sheet |
	sheet := self newSheet.
	#( -1 256 'wide' ) do: [ :each | self should: [ sheet widthOfColumn: 'A' put: each ] raise: XLSXValueError ].
	self should: [ sheet widthOfColumn: 16385 put: 5 ] raise: XLSXValueError.
	self should: [ sheet widthOfColumn: 0 put: 5 ] raise: XLSXValueError
]

{ #category : 'tests' }
XLSXLayoutTest >> testFilter [

	| book sheet |
	book := XLSXWorkbook new.
	sheet := book addSheetNamed: 'It''s data'.
	sheet filterArea: 'A1:C9'.
	self assert: (self rereadSheet: sheet) filterArea asString equals: 'A1:C9'.
	self assert: (book part contents utf8Decoded includesSubstring:
			 '<definedName name="_xlnm._FilterDatabase" localSheetId="0" hidden="1">''It''''s data''!$A$1:$C$9</definedName>').
	sheet filterArea: nil.
	self assert: (self rereadSheet: sheet) filterArea isNil.
	self deny: (book part contents utf8Decoded includesSubstring: '_FilterDatabase')
]

{ #category : 'tests' }
XLSXLayoutTest >> testFilterThatHidesRowsStays [

	| sheet |
	sheet := (XLSXBookFixture new
		          sheet: 'Data'
		          with:
			          '<sheetData/><autoFilter ref="A1:B5"><filterColumn colId="0"><filters><filter val="a"/></filters></filterColumn></autoFilter>';
		          workbook) sheets first.
	self
		should: [ sheet filterArea: 'A1:B9' ]
		raise: XLSXEditError
		whoseDescriptionIncludes: 'hides rows'
		description: 'The rows would stay hidden'.
	self assert: sheet filterArea asString equals: 'A1:B5'
]

{ #category : 'tests' }
XLSXLayoutTest >> testFreezeKeepsTheRestOfTheView [

	| sheet source |
	sheet := (XLSXBookFixture new
		          sheet: 'Data'
		          with:
			          '<sheetViews><sheetView showGridLines="0" topLeftCell="A9" workbookViewId="0"><selection activeCell="B9"/></sheetView></sheetViews><sheetData/>';
		          workbook) sheets first.
	sheet freezeRows: 1 columns: 0.
	source := self sourceOf: sheet.
	self assert: (source includesSubstring: 'showGridLines="0"').
	self deny: (source includesSubstring: 'topLeftCell="A9"').
	self assert: (source includesSubstring:
			 '<pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/><selection pane="bottomLeft"/></sheetView>')
]

{ #category : 'tests' }
XLSXLayoutTest >> testFrozenRows [

	| sheet read |
	sheet := self newSheet.
	sheet freezeRows: 1 columns: 2.
	read := self rereadSheet: sheet.
	self assert: read frozenRows equals: 1.
	self assert: read frozenColumns equals: 2.
	self assert: ((self sourceOf: sheet) includesSubstring:
			 '<pane xSplit="2" ySplit="1" topLeftCell="C2" activePane="bottomRight" state="frozen"/>').
	sheet freezeRows: 0 columns: 0.
	self assert: (self rereadSheet: sheet) frozenRows equals: 0.
	self deny: ((self sourceOf: sheet) includesSubstring: '<pane')
]

{ #category : 'tests' }
XLSXLayoutTest >> testLinkOfManyCells [

	| sheet |
	sheet := (XLSXBookFixture new
		          sheet: 'Data' with: '<sheetData/><hyperlinks><hyperlink ref="A1:B2" location="Data!C3"/></hyperlinks>';
		          workbook) sheets first.
	self assert: (sheet linkAt: 'B2') equals: '#Data!C3'.
	self should: [ sheet linkAt: 'B2' put: '#Data!D4' ] raise: XLSXEditError
]

{ #category : 'tests' }
XLSXLayoutTest >> testLinks [

	| sheet read |
	sheet := self newSheet.
	sheet at: 'A1' put: 'site'.
	sheet
		linkAt: 'A1' put: 'https://example.org/?a=1&b=2';
		linkAt: 'A2' put: '#Data!B5'.
	read := self rereadSheet: sheet.
	self assert: (read linkAt: 'A1') equals: 'https://example.org/?a=1&b=2'.
	self assert: (read linkAt: 'A2') equals: '#Data!B5'.
	self assert: (read linkAt: 'A3') isNil.
	self assert: (read at: 'A1') equals: 'site'
]

{ #category : 'tests' }
XLSXLayoutTest >> testMerge [

	| sheet |
	sheet := self newSheet.
	sheet at: 'A1' put: 'title'.
	sheet mergeArea: 'A1:C1'.
	self assert: ((self rereadSheet: sheet) mergedAreas collect: [ :each | each asString ] as: Array) equals: #( 'A1:C1' ).
	self should: [ sheet mergeArea: 'C1:D1' ] raise: XLSXEditError.
	self should: [ sheet mergeArea: 'F1' ] raise: XLSXEditError
]

{ #category : 'tests' }
XLSXLayoutTest >> testMergeHidesNoValue [

	| sheet |
	sheet := self newSheet.
	sheet at: 'B1' put: 5.
	self
		should: [ sheet mergeArea: 'A1:B1' ]
		raise: XLSXEditError
		whoseDescriptionIncludes: 'B1 has a value'
		description: 'The value would not be shown'.
	self assertEmpty: sheet mergedAreas
]

{ #category : 'tests' }
XLSXLayoutTest >> testNewTable [

	| sheet table |
	sheet := self sheetForTables.
	self assert: (sheet addTableNamed: 'Sales' area: 'A1:B3') name equals: 'Sales'.
	table := (self rereadSheet: sheet) tables first.
	self assert: table name equals: 'Sales'.
	self assert: table area asString equals: 'A1:B3'.
	self assert: table columnNames asArray equals: #( 'Name' 'Price' )
]

{ #category : 'tests' }
XLSXLayoutTest >> testReplaceAndRemoveLinks [
	"No relationship stays without a link that uses it."

	| sheet |
	sheet := self newSheet.
	sheet linkAt: 'A1' put: 'https://example.org/one'.
	sheet linkAt: 'A1' put: 'https://example.org/two'.
	self assert: (sheet linkAt: 'A1') equals: 'https://example.org/two'.
	self
		assert: ((sheet part relationships ofType: 'hyperlink') collect: [ :each | each target ] as: Array)
		equals: #( 'https://example.org/two' ).
	sheet linkAt: 'A1' put: nil.
	self assert: (sheet linkAt: 'A1') isNil.
	self assertEmpty: (sheet part relationships ofType: 'hyperlink').
	self deny: ((self sourceOf: sheet) includesSubstring: 'hyperlink')
]

{ #category : 'tests' }
XLSXLayoutTest >> testTwoTablesHaveTheirOwnIdentifiers [

	| sheet |
	sheet := self sheetForTables.
	sheet at: 'D1' put: 'Other'.
	sheet
		addTableNamed: 'One' area: 'A1:B3';
		addTableNamed: 'Two' area: 'D1:D3'.
	self assert: ((self rereadSheet: sheet) tables collect: [ :each | each root attributeAt: #id ] as: Array) equals: #( '1' '2' )
]

{ #category : 'tests' }
XLSXLayoutTest >> testWidthDividesAGroup [
	"The columns B to E have one element, whose style each part keeps."

	| sheet |
	sheet := (XLSXBookFixture new
		          sheet: 'Data' with: '<cols><col min="2" max="5" width="9" style="0" customWidth="1"/></cols><sheetData/>';
		          workbook) sheets first.
	sheet widthOfColumn: 'C' put: 30.
	self assert: ((self sourceOf: sheet) includesSubstring:
			 '<cols><col min="2" max="2" width="9" style="0" customWidth="1"/><col min="3" max="3" width="30" style="0" customWidth="1"/><col min="4" max="5" width="9" style="0" customWidth="1"/></cols>')
]

{ #category : 'tests' }
XLSXLayoutTest >> testWidths [

	| sheet read |
	sheet := self newSheet.
	sheet
		widthOfColumn: 'C' put: 20;
		widthOfColumn: 1 put: 8.5;
		widthOfColumn: 'C' put: 21.
	read := self rereadSheet: sheet.
	self assert: (read widthOfColumn: 'A') equals: 8.5.
	self assert: (read widthOfColumn: 'C') equals: 21.
	self assert: (read widthOfColumn: 'B') isNil
]
