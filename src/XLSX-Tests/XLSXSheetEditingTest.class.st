"
I test the sheets added to a workbook and removed from it.
"
Class {
	#name : 'XLSXSheetEditingTest',
	#superclass : 'XLSXTestCase',
	#category : 'XLSX-Tests-Tests',
	#package : 'XLSX-Tests',
	#tag : 'Tests'
}

{ #category : 'support' }
XLSXSheetEditingTest >> assertRefused: aBlock in: aWorkbook because: aString [

	| before |
	before := aWorkbook bytes.
	self
		should: aBlock
		raise: XLSXEditError
		whoseDescriptionIncludes: aString
		description: 'The reason of the refusal'.
	self assert: aWorkbook bytes equals: before
]

{ #category : 'support' }
XLSXSheetEditingTest >> fixture [

	^ XLSXBookFixture new
		  rows: '<row r="1"><c r="A1"><v>1</v></c></row>';
		  rows: '<row r="1"><c r="A1"><v>2</v></c></row>';
		  rows: '<row r="1"><c r="A1"><v>3</v></c></row>'
]

{ #category : 'tests' }
XLSXSheetEditingTest >> testAddSheet [

	| book sheet |
	book := self fixture workbook.
	sheet := book addSheetNamed: 'Profits & <losses>'.
	sheet at: 'B2' put: 'x'.
	book sheets first at: 'B1' putFormula: '''Profits & <losses>''!B2'.
	self assert: (book sheetNamed: 'Profits & <losses>') identicalTo: sheet.
	book := self reread: book.
	self assert: (book sheets collect: [ :each | each name ] as: Array) equals: #( 'Sheet1' 'Sheet2' 'Sheet3' 'Profits & <losses>' ).
	self assert: (book sheets last at: 'B2') equals: 'x'.
	self assert: (book sheets first at: 'A1') equals: 1.
	self assert: (book sheets collect: [ :each | each identifier ] as: Set) size equals: 4
]

{ #category : 'tests' }
XLSXSheetEditingTest >> testAddSheetAfterARemoval [

	| book |
	book := self fixture workbook.
	book removeSheet: book sheets last.
	(book addSheetNamed: 'Sheet3') at: 'A1' put: 9.
	book := self reread: book.
	self assert: (book sheets collect: [ :each | each at: 'A1' ] as: Array) equals: #( 1 2 9 )
]

{ #category : 'tests' }
XLSXSheetEditingTest >> testAddSheetWithABadName [

	| book |
	book := self fixture workbook.
	{
		''.
		'  '.
		(String new: 32 withAll: $a).
		'a/b'.
		'a[1]'.
		'''a'.
		'history'.
		'SHEET2' } do: [ :each | self should: [ book addSheetNamed: each ] raise: XLSXValueError ].
	self assert: book sheets size equals: 3.
	book addSheetNamed: (String new: 31 withAll: $a).
	self assert: book sheets size equals: 4
]

{ #category : 'tests' }
XLSXSheetEditingTest >> testNamesOfARemovedSheet [
	"A name that belongs to one sheet has the index of the sheet."

	| book |
	book := self fixture
		        epilogue:
			        '<definedNames><definedName name="rate" localSheetId="1">Sheet2!$A$1</definedName><definedName name="rate" localSheetId="2">Sheet3!$A$1</definedName><definedName name="all">Sheet1!$A$1</definedName></definedNames>';
		        workbook.
	self assertRefused: [ book removeSheet: book sheets first ] in: book because: 'the name ''all'' uses it'.
	book removeSheet: book sheets second.
	book := self reread: book.
	self assert: (book names collect: [ :each | each formula ] as: Array) equals: #( 'Sheet3!$A$1' 'Sheet1!$A$1' ).
	self assert: book names first sheet name equals: 'Sheet3'
]

{ #category : 'tests' }
XLSXSheetEditingTest >> testOpenTabAfterARemoval [

	#( #( 1 0 0 ) #( 1 1 0 ) #( 1 2 1 ) #( 0 2 1 ) ) do: [ :each |
			| book view |
			book := self fixture
				        prologue: ('<bookViews><workbookView activeTab="{1}"/></bookViews>' format: { each second });
				        workbook.
			book removeSheet: (book sheets at: each first + 1).
			view := ((self reread: book) document root elementsAt: #bookViews named: #workbookView) first.
			self assert: (view integerAt: #activeTab) equals: each third ]
]

{ #category : 'tests' }
XLSXSheetEditingTest >> testPartsOfARemovedSheet [
	"The picture is also on the second sheet, so only the drawing goes."

	| fixture book |
	fixture := self fixture.
	#( 1 2 ) do: [ :each |
			fixture
				relationshipsOfSheet: each are: { ('drawing' -> ('../drawings/drawing{1}.xml' format: { each })) };
				part: ('xl/drawings/drawing{1}.xml' format: { each }) contents: '<wsDr/>';
				part: ('xl/drawings/_rels/drawing{1}.xml.rels' format: { each })
				contents: (fixture relationships: { ('image' -> '../media/image1.xml') }) ].
	fixture part: 'xl/media/image1.xml' contents: '<picture/>'.
	book := fixture workbook.
	book removeSheet: book sheets first.
	book := self reread: book.
	#( 'xl/worksheets/sheet1.xml' 'xl/worksheets/_rels/sheet1.xml.rels' 'xl/drawings/drawing1.xml' 'xl/drawings/_rels/drawing1.xml.rels' )
		do: [ :each | self assert: (book package partNamed: each) isNil ].
	#( 'xl/worksheets/sheet2.xml' 'xl/drawings/drawing2.xml' 'xl/media/image1.xml' ) do: [ :each |
		self deny: (book package partNamed: each) isNil ]
]

{ #category : 'tests' }
XLSXSheetEditingTest >> testRemoveSheet [

	| book |
	book := self fixture workbook.
	book removeSheet: (book sheetNamed: 'Sheet2').
	book := self reread: book.
	self assert: (book sheets collect: [ :each | each name ] as: Array) equals: #( 'Sheet1' 'Sheet3' ).
	self assert: (book sheets collect: [ :each | each at: 'A1' ] as: Array) equals: #( 1 3 ).
	self assert: (book package partNamed: 'xl/worksheets/sheet2.xml') isNil
]

{ #category : 'tests' }
XLSXSheetEditingTest >> testRemoveSheetOfAnotherWorkbook [

	self should: [ self fixture workbook removeSheet: self fixture workbook sheets first ] raise: XLSXValueError
]

{ #category : 'tests' }
XLSXSheetEditingTest >> testRemoveTheOnlyVisibleSheet [

	| book |
	book := XLSXBookFixture new
		        rows: '';
		        sheet: 'Hidden' attributes: 'state="hidden"' with: '<sheetData/>';
		        workbook.
	self assertRefused: [ book removeSheet: book sheets first ] in: book because: 'not hidden'.
	book removeSheet: book sheets second.
	self assert: (self reread: book) sheets size equals: 1
]

{ #category : 'tests' }
XLSXSheetEditingTest >> testResultsThatCountTheSheetsAreRemoved [

	| rows book |
	rows := '<row r="1"><c r="A1"><f>SHEETS()</f><v>2</v></c><c r="B1"><f>1+1</f><v>2</v></c></row>'.
	book := XLSXBookFixture new
		        rows: rows;
		        rows: '';
		        workbook.
	book addSheetNamed: 'New'.
	self assert: ((self reread: book) sheets first at: 'A1') equals: nil.
	self assert: ((self reread: book) sheets first at: 'B1') equals: 2.
	book := XLSXBookFixture new
		        rows: rows;
		        rows: '';
		        workbook.
	book removeSheet: book sheets second.
	self assert: ((self reread: book) sheets first at: 'A1') equals: nil
]

{ #category : 'tests' }
XLSXSheetEditingTest >> testSheetThatOthersUseIsNotRemoved [

	{ 'Sheet2!A1'. 'SUM(sheet2!A:A)'. 'SUM(Sheet1:Sheet3!A1)'. 'Sheet2!rate*2' } do: [ :each |
			| book |
			book := self fixture workbook.
			book sheets first at: 'B1' putFormula: each.
			self assertRefused: [ book removeSheet: book sheets second ] in: book because: each ]
]
