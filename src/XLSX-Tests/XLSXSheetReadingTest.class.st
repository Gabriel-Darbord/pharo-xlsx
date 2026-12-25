"
I test the sheets, the rows, the merged cells and the names of a workbook.
"
Class {
	#name : 'XLSXSheetReadingTest',
	#superclass : 'XLSXTestCase',
	#category : 'XLSX-Tests-Reading',
	#package : 'XLSX-Tests',
	#tag : 'Reading'
}

{ #category : 'tests' }
XLSXSheetReadingTest >> testFindsSheetsByName [

	| workbook |
	workbook := self workbookWithRows: ''.
	self assert: (workbook sheetNamed: 'sheet1') equals: workbook sheets first.
	self should: [ workbook sheetNamed: 'Sheet2' ] raise: XLSXValueError.
	self assert: (workbook sheetNamed: 'Sheet2' ifAbsent: [ 0 ]) equals: 0
]

{ #category : 'tests' }
XLSXSheetReadingTest >> testReadsHiddenSheets [

	| workbook |
	workbook := XLSXBookFixture new
		            sheet: 'Seen' with: '<sheetData/>';
		            sheet: 'Hidden' attributes: 'state="hidden"' with: '<sheetData/>';
		            sheet: 'Very hidden' attributes: 'state="veryHidden"' with: '<sheetData/>';
		            workbook.
	self assert: (workbook sheets collect: [ :each | each isHidden ] as: Array) equals: #( false true true ).
	self assert: (workbook sheetNamed: 'Very hidden') isVeryHidden.
	self deny: (workbook sheetNamed: 'Hidden') isVeryHidden
]

{ #category : 'tests' }
XLSXSheetReadingTest >> testReadsMergedCells [

	| sheet |
	sheet := (XLSXBookFixture new
		          sheet: 'One' with: '<sheetData/><mergeCells count="2"><mergeCell ref="A1:B2"/><mergeCell ref="D4:D9"/></mergeCells>';
		          workbook) sheets first.
	self assert: (sheet mergedAreas collect: [ :each | each asString ] as: Array) equals: #( 'A1:B2' 'D4:D9' ).
	self assert: (sheet mergedAreaAt: 'B1') asString equals: 'A1:B2'.
	self assert: (sheet mergedAreaAt: 'C1') isNil
]

{ #category : 'tests' }
XLSXSheetReadingTest >> testReadsNames [

	| workbook rate |
	workbook := XLSXBookFixture new
		            rows: '';
		            rows: '';
		            epilogue:
			            '<definedNames><definedName name="Rate">Sheet1!$B$2</definedName><definedName name="Rate" localSheetId="1" hidden="1">0.2</definedName></definedNames>';
		            workbook.
	self assert: workbook names size equals: 2.
	rate := workbook nameAt: 'rate'.
	self assert: rate formula equals: 'Sheet1!$B$2'.
	self assert: rate area asString equals: 'B2'.
	self assert: rate sheet isNil.
	self assert: workbook names last sheet equals: workbook sheets second.
	self assert: workbook names last isHidden.
	self assert: workbook names last area isNil
]

{ #category : 'tests' }
XLSXSheetReadingTest >> testReadsPrefixedXML [
	"The names of the elements may have a prefix."

	| sheet fixture |
	fixture := XLSXBookFixture new.
	fixture rows: ''.
	sheet := fixture workbook sheets first.
	sheet part contents:
		'<x:worksheet xmlns:x="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><x:sheetData><x:row r="1"><x:c r="A1"><x:f>1+1</x:f><x:v>2</x:v></x:c></x:row></x:sheetData></x:worksheet>'
			utf8Encoded.
	self assert: (sheet at: 'A1') equals: 2.
	self assert: (sheet formulaAt: 'A1') equals: '1+1'
]

{ #category : 'tests' }
XLSXSheetReadingTest >> testReadsRowsAndCellsWithoutNumbers [
	"A file may leave out the numbers of rows and the addresses of cells: each follows the one before it."

	| sheet |
	sheet := (self workbookWithRows:
		          '<row><c><v>1</v></c><c r="C1"><v>2</v></c><c><v>3</v></c></row><row r="4"><c><v>4</v></c></row><row><c><v>5</v></c></row>')
		         sheets first.
	self assert: (sheet rowAt: 1) values equals: #( 1 nil 2 3 ).
	self assert: (sheet rows collect: [ :each | each number ] as: Array) equals: #( 1 4 5 ).
	self assert: (sheet at: 'A5') equals: 5
]

{ #category : 'tests' }
XLSXSheetReadingTest >> testReadsTheStylesOfCells [

	| style |
	style := ((XLSXBookFixture new
		           styles:
			           '<fonts><font><sz val="11"/></font><font><b/><name val="Arial"/></font></fonts><fills><fill/></fills><borders><border/></borders><cellXfs><xf/><xf numFmtId="9" fontId="1"><alignment horizontal="center"/></xf></cellXfs>';
		           rows: '<row r="1"><c r="A1" s="1"/><c r="B1" s="9"><v>1</v></c></row>';
		           workbook) sheets first cellAt: 'A1') style.
	self assert: style numberFormat code equals: '0%'.
	self assert: ((style font elementNamed: #name) attributeAt: #val) equals: 'Arial'.
	self assert: (style alignment attributeAt: #horizontal) equals: 'center'
]

{ #category : 'tests' }
XLSXSheetReadingTest >> testRefusesRowsAndCellsOutOfOrder [

	#( '<row r="2"/><row r="1"/>' '<row r="1"/><row r="1"/>' '<row r="0"/>' '<row r="x"/>' '<row r="1048577"/>' '<row r="1"><c r="B1"/><c r="A1"/></row>'
	   '<row r="1"><c r="A2"/></row>' '<row r="1"><c r="B"/></row>' ) do: [ :each |
		self should: [ (self workbookWithRows: each) sheets first rowsDo: [ :row | row cells ] ] raise: XLSXFormatError ]
]

{ #category : 'tests' }
XLSXSheetReadingTest >> testRefusesTheBinaryFormat [

	self
		should: [
				XLSXBookFixture new
					mainType: 'application/vnd.ms-excel.sheet.binary.macroEnabled.main';
					workbook ]
		raise: XLSXUnsupportedFormatError
]

{ #category : 'tests' }
XLSXSheetReadingTest >> testWalksOverRowsWithoutKeepingThem [

	| sheet numbers |
	sheet := (self workbookWithRows:
		          '<row r="1"><c r="A1"><v>1</v></c></row><row r="3"><c r="A3"><v>3</v></c><c r="B3"><v>4</v></c></row>') sheets first.
	numbers := OrderedCollection new.
	sheet rowsDo: [ :each | numbers add: each number -> each values ].
	self assert: numbers asArray equals: {
			(1 -> #( 1 )).
			(3 -> #( 3 4 )) }.
	numbers removeAll.
	sheet cellsDo: [ :each | numbers add: each reference asString ].
	self assert: numbers asArray equals: #( 'A1' 'A3' 'B3' )
]
