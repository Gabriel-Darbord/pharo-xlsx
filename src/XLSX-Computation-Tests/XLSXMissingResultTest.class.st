"
I test that a formula which cannot be computed has no result, and says why.
"
Class {
	#name : 'XLSXMissingResultTest',
	#superclass : 'XLSXTestCase',
	#category : 'XLSX-Computation-Tests',
	#package : 'XLSX-Computation-Tests'
}

{ #category : 'support' }
XLSXMissingResultTest >> assert: aFormula in: aSheet isMissingBecause: aString [
	"Also when IFERROR is around it."

	{
		aFormula.
		('IFERROR({1},0)' format: { aFormula }) } do: [ :each |
			| missing |
			aSheet at: 'Z99' putFormula: each.
			missing := aSheet workbook compute notComputed detect: [ :one | one cell reference asString = 'Z99' ].
			self assert: missing reason equals: aString.
			self assert: (aSheet at: 'Z99') equals: nil ]
]

{ #category : 'tests' }
XLSXMissingResultTest >> testArrayAroundAnotherFormula [
	"The file is wrong. The formula inside keeps its own result, also for a formula that comes later."

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="A1"><f t="array" ref="A1:A3">FOO()</f><v>1</v></c></row><row r="2"><c r="A2"><f>1+1</f><v>2</v></c></row><row r="3"><c r="A3"><v>3</v></c></row>'.
	sheet at: 'B1' putFormula: 'A2+1'.
	sheet workbook computeAll.
	sheet at: 'B2' putFormula: 'A2+2'.
	self assert: sheet workbook compute notComputed size equals: 1.
	self assert: (#( 'A1' 'A2' 'A3' 'B1' 'B2' ) collect: [ :each | sheet at: each ]) equals: #( nil 2 nil 3 4 )
]

{ #category : 'tests' }
XLSXMissingResultTest >> testArrayOfOneCellThatIsNotItsFormula [

	#( 'A1' 'A1:A1' ) do: [ :each |
			| sheet |
			sheet := self sheetWithRows:
				         ('<row r="1"><c r="A1"><v>123</v></c><c r="B1"><f t="array" ref="{1}">A1*2</f></c><c r="C1"><f>B1+1</f></c></row>'
					          format: { each }).
			self
				assert: (sheet workbook computeAll notComputed collect: [ :missing | missing printString ])
				equals:
				#( 'Sheet1!B1: the cells of the array do not begin at its formula'
				   'Sheet1!C1: reads Sheet1!B1, where the cells of the array do not begin at its formula' ).
			self assert: (sheet at: 'A1') equals: 123 ]
]

{ #category : 'tests' }
XLSXMissingResultTest >> testArrayThatDoesNotBeginAtItsFormula [
	"The file is wrong. The values around the formula are not its results, so they stay."

	| sheet missing |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="A1"><v>7</v></c><c r="B1"><f t="array" ref="A1:A2">{1;2}</f><v>1</v></c></row><row r="2"><c r="B2"><v>789</v></c></row>'.
	missing := sheet workbook computeAll notComputed.
	self
		assert: (missing collect: [ :each | each printString ])
		equals: #( 'Sheet1!B1: the cells of the array do not begin at its formula' ).
	self
		assert: (self rowsOf: (self rereadSheet: sheet))
		equals:
		'<row r="1"><c r="A1"><v>7</v></c><c r="B1"><f t="array" ref="A1:A2">{1;2}</f></c></row><row r="2"><c r="B2"><v>789</v></c></row>'
]

{ #category : 'tests' }
XLSXMissingResultTest >> testArrayWithoutAllItsResults [
	"What reads the array loses its result with it."

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="A1"><f t="array" ref="A1:A2">FOO()</f><v>1</v></c><c r="B1"><f>A1+1</f><v>2</v></c><c r="C1"><f>B1+1</f></c></row>'.
	self assert: sheet workbook compute notComputed size equals: 3.
	self
		assert: (self rowsOf: (self rereadSheet: sheet))
		equals: '<row r="1"><c r="A1"><f t="array" ref="A1:A2">FOO()</f></c><c r="B1"><f>A1+1</f></c><c r="C1"><f>B1+1</f></c></row>'
]

{ #category : 'tests' }
XLSXMissingResultTest >> testCellThatCannotBeRead [

	self
		assert: 'A1+1'
		in: (self sheetWithRows: '<row r="1"><c r="A1" t="e"><v>#NEW!</v></c></row>')
		isMissingBecause: 'a cell cannot be read: #NEW! is an error that the library does not know'.
	self
		assert: 'A1+1'
		in: (self sheetWithRows: '<row r="1"><c r="A1"><v>one</v></c></row>')
		isMissingBecause: 'a cell cannot be read: ''one'' is not a number'
]

{ #category : 'tests' }
XLSXMissingResultTest >> testCircle [

	| sheet missing |
	sheet := self newSheet.
	sheet at: 'A1' putFormula: 'B1+1'.
	sheet at: 'B1' putFormula: 'A1+1'.
	sheet at: 'C1' putFormula: 'A1'.
	missing := sheet workbook compute notComputed.
	self assert: (missing collect: [ :each | each reason ] as: Set) asArray equals: #( 'the cell needs its own value' ).
	self assert: missing size equals: 3
]

{ #category : 'tests' }
XLSXMissingResultTest >> testDataTable [

	| sheet missing |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="A1"><f t="dataTable" ref="A1:A2" dt2D="0" r1="B1"/><v>1</v></c><c r="B1"><v>1</v></c><c r="C1"><f>A2</f><v>2</v></c></row><row r="2"><c r="A2"><v>2</v></c></row>'.
	missing := sheet workbook computeAll notComputed.
	self
		assert: (missing collect: [ :each | each printString ])
		equals: #( 'Sheet1!A1: it is a data table' 'Sheet1!C1: reads Sheet1!A1, where it is a data table' ).
	self assert: (sheet at: 'A2') equals: nil
]

{ #category : 'tests' }
XLSXMissingResultTest >> testDynamicArrayOfAnotherSize [
	"The cell says with cm that the array decides how many cells it fills."

	| rows sheet |
	rows := '<row r="1"><c r="A1"><v>1</v></c><c r="B1" cm="1"><f t="array" ref="B1:B2">_xlfn._xlws.FILTER(A1:A3,A1:A3&gt;1)</f><v>2</v></c></row><row r="2"><c r="A2"><v>2</v></c><c r="B2"><v>3</v></c></row><row r="3"><c r="A3"><v>3</v></c></row>'.
	sheet := self sheetWithRows: rows.
	sheet at: 'A3' put: 5.
	self assertEmpty: sheet workbook compute notComputed.
	self assert: (sheet at: 'B2') equals: 5.
	sheet at: 'A1' put: 6.
	self
		assert: sheet workbook compute notComputed first reason
		equals: 'the array has another size now than the cells that it fills in the file'.
	self assert: (sheet at: 'B1') equals: nil.
	self assert: (sheet at: 'B2') equals: nil
]

{ #category : 'tests' }
XLSXMissingResultTest >> testFormulaThatCannotBeRead [

	| missing |
	missing := (self workbookWithRows: '<row r="1"><c r="A1"><f>1+*</f></c></row>') compute notComputed.
	self assert: missing size equals: 1.
	self assert: (missing first reason beginsWith: 'the formula cannot be read: ')
]

{ #category : 'tests' }
XLSXMissingResultTest >> testFunctionOfLibreOffice [
	"Excel does not have it, so it may be a macro."

	self assert: 'ROT13("a")' in: self newSheet isMissingBecause: 'ROT13 is a macro, or a function that the library does not have'
]

{ #category : 'tests' }
XLSXMissingResultTest >> testMacroWithName [

	| workbook |
	workbook := XLSXBookFixture new
		            rows: '<row r="1"><c r="A1"><f>Run(1)</f></c><c r="B1"><f>Broken</f></c></row>';
		            epilogue:
			            '<definedNames><definedName name="Run" function="1" vbProcedure="1">NA()</definedName><definedName name="Broken">1+*</definedName></definedNames>';
		            workbook.
	self assert: workbook compute notComputed first reason equals: 'Run is a macro'.
	self assert: (workbook compute notComputed second reason beginsWith: 'the name Broken cannot be read: ')
]

{ #category : 'tests' }
XLSXMissingResultTest >> testMissingFunction [

	self assert: 'FOO(1)' in: self newSheet isMissingBecause: 'FOO is a macro, or a function that the library does not have'.
	self assert: '_xlfn.GROUPBY(A1,A1,A1)' in: self newSheet isMissingBecause: 'the library has no function GROUPBY'.
	self
		assert: '_xlfn.MAP(A1,_xleta.FOO)'
		in: self newSheet
		isMissingBecause: 'FOO is a macro, or a function that the library does not have'
]

{ #category : 'tests' }
XLSXMissingResultTest >> testNameThatNobodyDefined [
	"Excel gives this error too."

	| sheet |
	sheet := self newSheet.
	sheet at: 'A1' putFormula: 'Nobody+1'.
	self assertEmpty: sheet workbook compute notComputed.
	self assert: (sheet at: 'A1') equals: (XLSXErrorValue code: '#NAME?')
]

{ #category : 'tests' }
XLSXMissingResultTest >> testOtherWorkbook [

	self assert: '[1]Data!A1' in: self newSheet isMissingBecause: 'the formula reads another workbook'.
	self assert: 'SUM([1]!Total)' in: self newSheet isMissingBecause: 'the formula reads another workbook'
]

{ #category : 'tests' }
XLSXMissingResultTest >> testPrecisionAsShown [

	#( '0' 'false' ) do: [ :each |
			| workbook |
			workbook := XLSXBookFixture new
				            rows: '<row r="1"><c r="A1"><f>1/3</f></c></row>';
				            epilogue: ('<calcPr fullPrecision="{1}"/>' format: { each });
				            workbook.
			self assert: workbook compute notComputed first reason equals: 'the workbook computes with the numbers as they are shown' ]
]

{ #category : 'tests' }
XLSXMissingResultTest >> testReader [
	"Who reads a cell without a result has none either, and tells which cell is the first."

	| sheet missing |
	sheet := self newSheet.
	sheet at: 'A1' putFormula: 'FOO()'.
	sheet at: 'A2' putFormula: 'A1+1'.
	sheet at: 'A3' putFormula: 'SUM(A1:A2)'.
	sheet at: 'A4' putFormula: 'IF(TRUE,1,A1)'.
	missing := sheet workbook compute notComputed.
	self assert: (missing collect: [ :each | each address ]) equals: #( 'Data!A1' 'Data!A2' 'Data!A3' ).
	self assert: (missing collect: [ :each | each source ]) equals: #( 'Data!A1' 'Data!A1' 'Data!A1' ).
	self assert: (missing collect: [ :each | each isSource ]) equals: #( true false false ).
	self assert: (sheet at: 'A4') equals: 1
]

{ #category : 'tests' }
XLSXMissingResultTest >> testRowsMadeAtWriting [

	| sheet |
	sheet := self newSheet.
	(sheet workbook addSheetNamed: 'Large') writeRowsWith: [ :rows | rows nextPut: #( 1 ) ].
	self assert: 'SUM(Large!A:A)' in: sheet isMissingBecause: 'the rows of the sheet are made only when the workbook is written'
]

{ #category : 'tests' }
XLSXMissingResultTest >> testVeryLargeArray [
	"No cell of its area has a value, also when the file has an old one or no cell at all."

	| sheet missing |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="A1"><f t="array" ref="A1:A1000001">D1:D1000001</f></c><c r="B1"><f>A2+1</f></c><c r="C1"><f>SUM(A500:A600)</f></c><c r="D1"><v>1</v></c></row><row r="2"><c r="A2"><v>5</v></c></row>'.
	missing := sheet workbook computeAll notComputed.
	self
		assert: (missing collect: [ :each | each printString ])
		equals: #( 'Sheet1!A1: the array fills too many cells' 'Sheet1!B1: reads Sheet1!A1, where the array fills too many cells'
			   'Sheet1!C1: reads Sheet1!A1, where the array fills too many cells' ).
	self assert: (sheet at: 'A2') equals: nil
]

{ #category : 'tests' }
XLSXMissingResultTest >> testWhatExcelKnows [

	self assert: 'CELL("filename",A1)' in: self newSheet isMissingBecause: 'the library does not know what CELL("filename") tells'.
	self assert: 'CELL("row")' in: self newSheet isMissingBecause: 'the library does not know what CELL("row") tells'.
	self assert: 'INFO("release")' in: self newSheet isMissingBecause: 'the library does not know what INFO("release") tells'
]
