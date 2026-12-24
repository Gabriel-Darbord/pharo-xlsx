"
I test the values, the formulas and the dates that cells answer.
"
Class {
	#name : 'XLSXCellReadingTest',
	#superclass : 'XLSXTestCase',
	#category : 'XLSX-Tests-Reading',
	#package : 'XLSX-Tests',
	#tag : 'Reading'
}

{ #category : 'tests' }
XLSXCellReadingTest >> dateYear: year month: month day: day [

	^ DateAndTime
		  year: year
		  month: month
		  day: day
		  hour: 0
		  minute: 0
		  second: 0
		  offset: Duration zero
]

{ #category : 'tests' }
XLSXCellReadingTest >> testReadsArrayFormulas [

	| formula |
	formula := ((self workbookWithRows: '<row r="1"><c r="A1"><f t="array" ref="A1:A2">B1:B2*2</f><v>1</v></c></row>') sheets first
		            cellAt: 'A1') formulaObject.
	self assert: formula isArray.
	self assert: formula text equals: 'B1:B2*2'.
	self assert: formula area asString equals: 'A1:A2'
]

{ #category : 'tests' }
XLSXCellReadingTest >> testReadsBooleansAndErrors [

	| sheet |
	sheet := (self workbookWithRows:
		          '<row r="1"><c r="A1" t="b"><v>1</v></c><c r="B1" t="b"><v>0</v></c><c r="C1" t="e"><v>#DIV/0!</v></c></row>') sheets
		         first.
	self assert: (sheet rowAt: 1) values equals: {
			true.
			false.
			(XLSXErrorValue code: '#DIV/0!') }
]

{ #category : 'tests' }
XLSXCellReadingTest >> testReadsDatesByTheirFormat [

	| sheet |
	sheet := (XLSXBookFixture new
		          formats: #( 'yyyy-mm-dd' '0.00' '[h]:mm' 'hh:mm' );
		          rows:
			          '<row r="1"><c r="A1" s="1"><v>45292.5</v></c><c r="B1" s="2"><v>45292.5</v></c><c r="C1" s="3"><v>1.5</v></c><c r="D1" s="4"><v>0.25</v></c><c r="E1"><v>45292.5</v></c></row>';
		          workbook) sheets first.
	self assert: (sheet rowAt: 1) values equals: {
			(DateAndTime
				 year: 2024
				 month: 1
				 day: 1
				 hour: 12
				 minute: 0
				 second: 0
				 offset: Duration zero).
			45292.5.
			(Duration hours: 36).
			(Time hour: 6 minute: 0 second: 0).
			45292.5 }.
	self assert: (sheet cellAt: 'A1') number equals: 45292.5
]

{ #category : 'tests' }
XLSXCellReadingTest >> testReadsDatesInText [
	"The strict variant of the format writes dates as text."

	| sheet |
	sheet := (self workbookWithRows: '<row r="1"><c r="A1" t="d"><v>2024-01-31T12:00:00</v></c></row>') sheets first.
	self assert: (sheet at: 'A1') equals: (DateAndTime
			 year: 2024
			 month: 1
			 day: 31
			 hour: 12
			 minute: 0
			 second: 0
			 offset: Duration zero)
]

{ #category : 'tests' }
XLSXCellReadingTest >> testReadsDatesOfTheCalendarOf1904 [

	| workbook |
	workbook := XLSXBookFixture new
		            formats: #( 'yyyy-mm-dd' );
		            prologue: '<workbookPr date1904="1"/>';
		            rows: '<row r="1"><c r="A1" s="1"><v>1</v></c></row>';
		            workbook.
	self assert: workbook calendar startsIn1904.
	self assert: (workbook sheets first at: 'A1') equals: (self dateYear: 1904 month: 1 day: 2)
]

{ #category : 'tests' }
XLSXCellReadingTest >> testReadsDatesOfTheFirstStyle [
	"A cell without a style has the style 0, which may be a date."

	| sheet |
	sheet := (XLSXBookFixture new
		          styles: '<cellXfs count="1"><xf numFmtId="14"/></cellXfs>';
		          rows: '<row r="1"><c r="A1"><v>1</v></c></row>';
		          workbook) sheets first.
	self assert: (sheet at: 'A1') equals: (self dateYear: 1900 month: 1 day: 1)
]

{ #category : 'tests' }
XLSXCellReadingTest >> testReadsEscapedCharacters [
	"_x000D_ is how a file writes a character that XML does not have, and _x005F_ hides an underscore."

	| sheet |
	sheet := (self workbookWithRows:
		          '<row r="1"><c r="A1" t="inlineStr"><is><t>a_x000D_b</t></is></c><c r="B1" t="inlineStr"><is><t>_x005F_x000D_</t></is></c></row>')
		         sheets first.
	self assert: (sheet at: 'A1') equals: ('a{1}b' format: { Character cr }).
	self assert: (sheet at: 'B1') equals: '_x000D_'
]

{ #category : 'tests' }
XLSXCellReadingTest >> testReadsFormulasWithTheirLastResult [

	| sheet cell |
	sheet := (self workbookWithRows:
		          '<row r="1"><c r="A1"><v>2</v></c><c r="B1"><f>A1*2</f><v>4</v></c><c r="C1"><f>A1&lt;1</f></c></row>') sheets first.
	cell := sheet cellAt: 'B1'.
	self assert: cell hasFormula.
	self assert: cell formula equals: 'A1*2'.
	self assert: cell value equals: 4.
	self assert: (sheet formulaAt: 'C1') equals: 'A1<1'.
	self assert: (sheet at: 'C1') isNil.
	self assert: (sheet formulaAt: 'A1') isNil
]

{ #category : 'tests' }
XLSXCellReadingTest >> testReadsNumbers [

	| sheet |
	sheet := (self workbookWithRows:
		          '<row r="1"><c r="A1"><v>42</v></c><c r="B1"><v>4.2E1</v></c><c r="C1"><v>0.1</v></c><c r="D1"><v>-3</v></c></row>')
		         sheets first.
	self assert: (sheet rowAt: 1) values equals: #( 42 42.0 0.1 -3 ).
	self assert: (sheet at: 'A1') isInteger.
	self assert: (sheet at: 'B1') isFloat
]

{ #category : 'tests' }
XLSXCellReadingTest >> testReadsSharedFormulas [

	| sheet |
	sheet := (self workbookWithRows:
		          '<row r="1"><c r="B1"><f t="shared" ref="B1:B3" si="0">A1*$A$1</f><v>1</v></c></row><row r="2"><c r="B2"><f t="shared" si="0"/><v>2</v></c></row><row r="3"><c r="B3"><f t="shared" si="0"/><v>3</v></c></row>')
		         sheets first.
	self assert: (sheet formulaAt: 'B1') equals: 'A1*$A$1'.
	self assert: (sheet formulaAt: 'B3') equals: 'A3*$A$1'.
	self assert: (sheet cellAt: 'B3') formulaObject isShared.
	self assert: (sheet cellAt: 'B1') formulaObject area asString equals: 'B1:B3'
]

{ #category : 'tests' }
XLSXCellReadingTest >> testReadsStrings [

	| sheet |
	sheet := (XLSXBookFixture new
		          rows:
			          '<row r="1"><c r="A1" t="s"><v>1</v></c><c r="B1" t="inlineStr"><is><t>in line</t></is></c><c r="C1" t="str"><f>"a"</f><v>a</v></c><c r="D1" t="s"><v>0</v></c><c r="E1" t="s"><v>2</v></c></row>';
		          sharedStrings:
			          '<si><t/></si><si><t xml:space="preserve"> one &amp; two</t></si><si><r><t>ri</t></r><r><rPr><b/></rPr><t>ch</t></r><rPh sb="0" eb="1"><t>said</t></rPh></si>';
		          workbook) sheets first.
	self assert: (sheet rowAt: 1) values equals: #( ' one & two' 'in line' 'a' '' 'rich' )
]

{ #category : 'tests' }
XLSXCellReadingTest >> testRefusesWhatItDoesNotUnderstand [
	"The value is not dropped: the cell says what is wrong."

	| sheet |
	sheet := (self workbookWithRows:
		          '<row r="1"><c r="A1"><v>many</v></c><c r="B1" t="b"><v>maybe</v></c><c r="C1" t="s"><v>7</v></c><c r="D1"><v>1</v></c></row>')
		         sheets first.
	#( 'A1' 'B1' 'C1' ) do: [ :each | self should: [ sheet at: each ] raise: XLSXFormatError ].
	self assert: (sheet at: 'D1') equals: 1
]
