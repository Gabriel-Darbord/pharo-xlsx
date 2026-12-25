"
I test how values, formulas and styles are put in cells, and what stays as it was in the file.
"
Class {
	#name : 'XLSXCellEditingTest',
	#superclass : 'XLSXTestCase',
	#category : 'XLSX-Tests-Editing',
	#package : 'XLSX-Tests',
	#tag : 'Editing'
}

{ #category : 'tests' }
XLSXCellEditingTest >> testAddsCellsAndRowsInOrder [

	| sheet |
	sheet := self sheetWithRows: '<row r="2" spans="2:2"><c r="B2"><v>1</v></c></row><row r="5"/>'.
	sheet
		at: 'C2' put: 3;
		at: 'A2' put: 2;
		at: 'A1' put: true;
		at: 'A5' put: 4;
		at: 'A7' put: 'x';
		at: 'A3' put: 6.
	self
		assert: (self rowsOf: sheet)
		equals:
		'<row r="1"><c r="A1" t="b"><v>1</v></c></row><row r="2" spans="1:3"><c r="A2"><v>2</v></c><c r="B2"><v>1</v></c><c r="C2"><v>3</v></c></row><row r="3"><c r="A3"><v>6</v></c></row><row r="5"><c r="A5"><v>4</v></c></row><row r="7"><c r="A7" t="inlineStr"><is><t>x</t></is></c></row>'
]

{ #category : 'tests' }
XLSXCellEditingTest >> testChangesOnlyTheCell [

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="1" x="y">  <c r="A1" s="0"><v>1</v></c><!-- kept --><c r="B1"><v>2</v><extLst/></c></row> <row r="3"/>'.
	sheet at: 'B1' put: 5.
	self
		assert: (self rowsOf: sheet)
		equals: '<row r="1" x="y">  <c r="A1" s="0"><v>1</v></c><!-- kept --><c r="B1"><v>5</v><extLst/></c></row> <row r="3"/>'
]

{ #category : 'tests' }
XLSXCellEditingTest >> testClearsACellAndKeepsItsStyle [

	| sheet |
	sheet := self sheetWithRows: '<row r="1"><c r="A1" s="3" t="s"><v>1</v></c></row>'.
	sheet
		clearAt: 'A1';
		clearAt: 'B7'.
	self assert: (self rowsOf: sheet) equals: '<row r="1"><c r="A1" s="3"></c></row>'.
	self assert: (sheet at: 'A1') isNil
]

{ #category : 'tests' }
XLSXCellEditingTest >> testFillsASheetWithoutRows [

	| sheet |
	sheet := (XLSXBookFixture new
		          sheet: 'A' with: '<dimension ref="A1"/><sheetData/><pageMargins/>';
		          sheet: 'B' with: '<cols/><mergeCells/>';
		          workbook) sheets.
	sheet do: [ :each | each at: 'B2' put: 1 ].
	self assert: ((self sourceOf: sheet first) includesSubstring:
			 '<dimension ref="A1:B2"/><sheetData><row r="2"><c r="B2"><v>1</v></c></row></sheetData><pageMargins/>').
	self assert: ((self sourceOf: sheet second) includesSubstring:
			 '<cols/><sheetData><row r="2"><c r="B2"><v>1</v></c></row></sheetData><mergeCells/>')
]

{ #category : 'tests' }
XLSXCellEditingTest >> testKeepsTheDateFormatOfTheCell [

	| sheet |
	sheet := (XLSXBookFixture new
		          formats: #( 'dd/mm/yy' );
		          rows: '<row r="1"><c r="A1" s="1"><v>1</v></c></row>';
		          workbook) sheets first.
	sheet at: 'A1' put: (Date year: 2024 month: 1 day: 31).
	self assert: (self rowsOf: sheet) equals: '<row r="1"><c r="A1" s="1"><v>45322</v></c></row>'.
	self deny: sheet workbook styles part isChanged
]

{ #category : 'tests' }
XLSXCellEditingTest >> testKeepsThePrefixOfTheFile [

	| workbook |
	workbook := (XLSXBookFixture new
		             rows: '';
		             part: 'xl/worksheets/sheet1.xml'
		             contents:
			             '<x:worksheet xmlns:x="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><x:sheetData/></x:worksheet>')
		            workbook.
	workbook sheets first
		at: 'A1' put: 'a';
		at: 'B1' putFormula: '1'.
	self
		assert: (self sourceOf: workbook sheets first)
		equals:
		'<x:worksheet xmlns:x="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><x:sheetData><x:row r="1"><x:c r="A1" t="inlineStr"><x:is><x:t>a</x:t></x:is></x:c><x:c r="B1"><x:f>1</x:f></x:c></x:row></x:sheetData></x:worksheet>'
]

{ #category : 'tests' }
XLSXCellEditingTest >> testNewCellTakesTheStyleOfItsRowOrColumn [

	| sheet |
	sheet := (XLSXBookFixture new
		          sheet: 'A'
		          with:
			          '<cols><col min="2" max="3" style="4"/></cols><sheetData><row r="1" s="5" customFormat="1"/><row r="2" s="6"/></sheetData>';
		          workbook) sheets first.
	#( 'A1' 'B1' 'A2' 'C2' 'B3' 'D3' ) do: [ :each | sheet at: each put: 1 ].
	self assert: (#( 'A1' 'B1' 'A2' 'C2' 'B3' 'D3' ) collect: [ :each | (sheet cellAt: each) styleIndex ]) equals: #( 5 5 0 4 4 0 )
]

{ #category : 'tests' }
XLSXCellEditingTest >> testOtherPartsKeepTheirBytes [

	| workbook copy |
	workbook := (XLSXBookFixture new
		             formats: #( '0.0' );
		             rows: '<row r="1"><c r="A1"><v>1</v></c></row>';
		             rows: '';
		             part: 'xl/media/image1.xml' contents: 'picture') workbook.
	workbook sheets first at: 'A1' put: 2.
	copy := self reread: workbook.
	self
		assert: (copy package parts
				 reject: [ :each | each contents = (workbook package partNamed: each name) unchangedContents ]
				 thenCollect: [ :each | each name ]) asArray
		equals: #( 'xl/worksheets/sheet1.xml' )
]

{ #category : 'tests' }
XLSXCellEditingTest >> testPutsADateWithAFormat [

	| workbook sheet |
	workbook := self workbookWithRows: ''.
	workbook sheets first at: 'A1' put: (Date year: 2024 month: 1 day: 31).
	sheet := (self reread: workbook) sheets first.
	self assert: (sheet cellAt: 'A1') style numberFormat code equals: 'yyyy-mm-dd'.
	self assert: (sheet cellAt: 'A1') number equals: 45322.
	self assert: (sheet at: 'A1') asDate equals: (DateAndTime
			 year: 2024
			 month: 1
			 day: 31
			 offset: Duration zero) asDate
]

{ #category : 'tests' }
XLSXCellEditingTest >> testPutsAFormulaWithoutAValue [

	| sheet |
	sheet := self sheetWithRows: '<row r="1"><c r="A1" t="str"><v>1</v></c></row>'.
	sheet at: 'A1' putFormula: '=IF(B1<2,"a & b",1)'.
	self assert: (self rowsOf: sheet) equals: '<row r="1"><c r="A1"><f>IF(B1&lt;2,"a &amp; b",1)</f></c></row>'.
	self assert: (sheet formulaAt: 'A1') equals: 'IF(B1<2,"a & b",1)'.
	self assert: (sheet at: 'A1') isNil
]

{ #category : 'tests' }
XLSXCellEditingTest >> testReadsBackWhatWasPut [

	| workbook sheet values |
	workbook := self workbookWithRows: ''.
	values := {
		          42.
		          -1.5.
		          1.0e-7.
		          (1 / 4).
		          ' a <b> & "c" '.
		          'two
lines'.
		          '=1+1'.
		          '_x0041_'.
		          (String with: (Character value: 1) with: (Character value: 128512)).
		          ''.
		          true.
		          false.
		          (XLSXErrorValue code: '#N/A').
		          (DateAndTime
			           year: 2024
			           month: 2
			           day: 29
			           hour: 13
			           minute: 5
			           second: 7
			           offset: Duration zero).
		          (Time hour: 23 minute: 59 second: 59).
		          (Duration
			           days: 2
			           hours: 3
			           minutes: 4
			           seconds: 5) }.
	values doWithIndex: [ :each :row | workbook sheets first at: 1 @ row put: each ].
	sheet := (self reread: workbook) sheets first.
	values doWithIndex: [ :each :row | self assert: (sheet at: 1 @ row) equals: each ]
]

{ #category : 'tests' }
XLSXCellEditingTest >> testRefusesABrokenFormula [

	| sheet |
	sheet := self sheetWithRows: ''.
	#( '' '=' 'SUM(A1' 'SUM(A1))' '"a' 'SUM(A1;B1)' '{1;2' 'A1)' '''Sheet' 'T[a' ) do: [ :each |
		self should: [ sheet at: 'A1' putFormula: each ] raise: XLSXValueError ].
	self deny: sheet isChanged.
	sheet at: 'A1' putFormula: 'SUM({1,2;3,4})'
]

{ #category : 'tests' }
XLSXCellEditingTest >> testRefusesACellInsideAMergedArea [

	| sheet |
	sheet := (XLSXBookFixture new
		          sheet: 'A' with: '<sheetData/><mergeCells><mergeCell ref="A1:B2"/></mergeCells>';
		          workbook) sheets first.
	self should: [ sheet at: 'B2' put: 1 ] raise: XLSXEditError.
	self should: [ sheet at: 'B1' putFormula: '1' ] raise: XLSXEditError.
	self deny: sheet isChanged.
	sheet
		at: 'B2' put: nil;
		at: 'A1' put: 1.
	self assert: (sheet at: 'A1') equals: 1
]

{ #category : 'tests' }
XLSXCellEditingTest >> testRefusesACellOfAnArrayFormula [

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="A1"><f t="array" ref="A1:A2">B1:B2</f><v>1</v></c><c r="C1"><f t="array" ref="C1">B1</f><v>1</v></c></row><row r="2"><c r="A2"><v>1</v></c></row>'.
	#( 'A1' 'A2' ) do: [ :each |
			self should: [ sheet at: each put: 1 ] raise: XLSXEditError.
			self should: [ sheet clearAt: each ] raise: XLSXEditError ].
	self deny: sheet isChanged.
	sheet at: 'C1' put: 3.
	self assert: (sheet at: 'C1') equals: 3
]

{ #category : 'tests' }
XLSXCellEditingTest >> testRefusesAValueWithoutAPlace [

	| sheet |
	sheet := self sheetWithRows: ''.
	{
		Object new.
		Float nan.
		Float infinity.
		((2 raisedTo: 53) + 1).
		(10 raisedTo: 400).
		(String new: 32768 withAll: $a).
		(Date year: 1850 month: 1 day: 1) } do: [ :each | self should: [ sheet at: 'A1' put: each ] raise: XLSXValueError ].
	#( 'A0' 'XFE1' 'A1048577' '' 'A1:B2' ) do: [ :each | self should: [ sheet at: each put: 1 ] raise: XLSXValueError ].
	self deny: sheet isChanged
]

{ #category : 'tests' }
XLSXCellEditingTest >> testRefusesToEditARowThatIsNotKept [

	| sheet |
	sheet := self sheetWithRows: '<row r="1"><c r="A1"><v>1</v></c></row>'.
	sheet rowsDo: [ :row | self should: [ (row cellAt: 1) value: 2 ] raise: XLSXEditError ].
	self deny: sheet isChanged.
	sheet rows first at: 1 put: 2.
	self assert: (sheet at: 'A1') equals: 2
]

{ #category : 'tests' }
XLSXCellEditingTest >> testReplacesTheFirstCellOfASharedFormula [

	| workbook sheet |
	workbook := self workbookWithRows:
		            '<row r="1"><c r="B1"><f t="shared" ref="B1:B3" si="0">A1*2</f><v>2</v></c></row><row r="2"><c r="B2"><f t="shared" si="0"/><v>4</v></c></row><row r="3"><c r="B3"><f t="shared" si="0"/><v>6</v></c></row>'.
	workbook sheets first at: 'B1' put: 1.
	self
		assert: (self rowsOf: workbook sheets first)
		equals:
		'<row r="1"><c r="B1"><v>1</v></c></row><row r="2"><c r="B2"><f t="shared" si="0" ref="B2:B3">A2*2</f><v>4</v></c></row><row r="3"><c r="B3"><f t="shared" si="0"/><v>6</v></c></row>'.
	sheet := (self reread: workbook) sheets first.
	self assert: ((1 to: 3) collect: [ :each | sheet formulaAt: 2 @ each ]) equals: #( nil 'A2*2' 'A3*2' )
]

{ #category : 'tests' }
XLSXCellEditingTest >> testReplacesTheOnlyCellOfASharedFormula [

	| sheet |
	sheet := self sheetWithRows: '<row r="1"><c r="B1"><f t="shared" ref="B1" si="0">A1*2</f><v>2</v></c></row>'.
	sheet at: 'B1' putFormula: 'A2'.
	self assert: (self rowsOf: sheet) equals: '<row r="1"><c r="B1"><f>A2</f></c></row>'
]

{ #category : 'tests' }
XLSXCellEditingTest >> testWritesAFile [

	| file workbook |
	file := FileSystem memory / 'book.xlsx'.
	workbook := self workbookWithRows: ''.
	workbook sheets first at: 'A1' put: 1.
	workbook writeTo: file.
	workbook := XLSXWorkbook fromFile: file.
	workbook sheets first at: 'A1' put: 2.
	workbook writeTo: file.
	self assert: ((XLSXWorkbook fromFile: file) sheets first at: 'A1') equals: 2.
	self assert: file parent files size equals: 1.
	self should: [ workbook writeTo: file parent / 'book.xlsm' ] raise: XLSXEditError
]
