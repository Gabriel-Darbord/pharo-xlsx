"
I test what is computed after an edit, and how the file gets the results.
"
Class {
	#name : 'XLSXComputedResultTest',
	#superclass : 'XLSXTestCase',
	#category : 'XLSX-Computation-Tests',
	#package : 'XLSX-Computation-Tests'
}

{ #category : 'support' }
XLSXComputedResultTest >> assert: aFormula isWritten: aString [

	| sheet |
	sheet := self sheetWithRows: ('<row r="1"><c r="A1"><f>{1}</f></c></row>' format: { aFormula }).
	sheet workbook compute.
	self assert: (self rowsOf: (self rereadSheet: sheet)) equals: ('<row r="1"><c r="A1"{2}</c></row>' format: {
				 aFormula.
				 (aString format: { aFormula }) })
]

{ #category : 'support' }
XLSXComputedResultTest >> compute: aWorkbook at: aString [
	"The clock stands still, so no midnight comes during a test."

	^ (XLSXComputation of: aWorkbook)
		  host: (SFFixedHost now: (DateAndTime fromString: aString) seed: 1);
		  run;
		  yourself
]

{ #category : 'tests' }
XLSXComputedResultTest >> testArrayAroundAnotherFormula [
	"The file is wrong, but each formula has its own result, whatever is computed first."

	#( compute computeAll ) do: [ :each |
			| sheet |
			sheet := self sheetWithRows:
				         '<row r="1"><c r="A1"><f t="array" ref="A1:A3">{1;42;3}</f><v>1</v></c><c r="B1"><f>A2+1</f></c></row><row r="2"><c r="A2"><f>1+1</f><v>2</v></c></row>'.
			self assert: (sheet workbook perform: each) isComplete.
			self assert: (#( 'A1' 'A2' 'A3' 'B1' ) collect: [ :address | sheet at: address ]) equals: #( 1 2 3 3 ).
			self assert: sheet workbook compute computedCount equals: 0 ]
]

{ #category : 'tests' }
XLSXComputedResultTest >> testArrayWithoutAllItsResults [
	"The other cell of the array has no value in the file, or is not there."

	#( '' '<row r="2"><c r="A2"/></row>' '<row r="2"><c r="A2"><v/></c></row>' ) do: [ :each |
			| sheet |
			sheet := self sheetWithRows:
				         ('<row r="1"><c r="A1"><f t="array" ref="A1:A2">\{1;2\}</f><v>1</v></c><c r="B1"><f>A2+1</f></c></row>{1}' format:
					          { each }).
			self assert: sheet workbook compute computedCount equals: 2.
			self assert: (sheet at: 'A2') equals: 2.
			self assert: (sheet at: 'B1') equals: 3.
			self assert: sheet workbook compute computedCount equals: 0 ]
]

{ #category : 'tests' }
XLSXComputedResultTest >> testArraysThatCrossEachOther [
	"The file is wrong. What an edit computes is what a computation of all gives."

	| sheet addresses results |
	addresses := #( 'B1' 'A2' 'B2' 'C1' ).
	sheet := self sheetWithRows:
		         '<row r="1"><c r="B1"><f t="array" ref="B1:B2">D1:D2</f></c><c r="C1"><f>B2+1</f></c><c r="D1"><v>1</v></c></row><row r="2"><c r="A2"><f t="array" ref="A2:B2">D3:E3</f></c><c r="D2"><v>2</v></c></row><row r="3"><c r="D3"><v>3</v></c><c r="E3"><v>4</v></c></row>'.
	self assert: sheet workbook compute isComplete.
	#( 'D1' 'D2' 'D3' 'E3' ) do: [ :each |
			sheet at: each put: (sheet at: each) + 10.
			self assert: sheet workbook compute isComplete.
			results := addresses collect: [ :address | sheet at: address ].
			self assert: (sheet at: 'C1') equals: (sheet at: 'B2') + 1.
			sheet workbook computeAll.
			self assert: (addresses collect: [ :address | sheet at: address ]) equals: results ]
]

{ #category : 'tests' }
XLSXComputedResultTest >> testComputeAll [
	"A wrong result is replaced, and one that cannot be computed goes away."

	| sheet computation |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="A1"><f>1+1</f><v>9</v></c><c r="B1"><f>A1+1</f><v>3</v></c><c r="C1"><f>FOO()</f><v>7</v></c></row>'.
	self assert: sheet workbook compute computedCount equals: 0.
	self assert: (sheet at: 'A1') equals: 9.
	computation := sheet workbook computeAll.
	self assert: computation computedCount equals: 2.
	self deny: computation isComplete.
	self
		assert: (self rowsOf: (self rereadSheet: sheet))
		equals: '<row r="1"><c r="A1"><f>1+1</f><v>2</v></c><c r="B1"><f>A1+1</f><v>3</v></c><c r="C1"><f>FOO()</f></c></row>'
]

{ #category : 'tests' }
XLSXComputedResultTest >> testComputeAllKeepsTheBytes [
	"The same results change nothing, also when a number is written in another way."

	| workbook before |
	workbook := self workbookWithRows:
		            '<row r="1"><c r="A1"><f>1/2</f><v>5.0E-1</v></c><c r="B1" t="str"><f>"a"</f><v>a</v></c><c r="C1" t="b"><f>TRUE</f><v>1</v></c></row>'.
	before := workbook bytes.
	self assert: workbook computeAll computedCount equals: 3.
	self assert: workbook bytes equals: before
]

{ #category : 'tests' }
XLSXComputedResultTest >> testComputesOnlyWhatChanged [

	| sheet |
	sheet := self newSheet.
	sheet addRows: #( #( 1 ) #( 2 ) ).
	sheet
		at: 'B1' putFormula: 'A1*2';
		at: 'B2' putFormula: 'A2*2';
		at: 'B3' putFormula: 'SUM(B1:B2)'.
	self assert: sheet workbook compute computedCount equals: 3.
	self assert: sheet workbook compute computedCount equals: 0.
	#( 5 6 7 ) do: [ :each |
			sheet at: 'A1' put: each.
			self assert: (sheet at: 'B3') equals: nil.
			self assert: (sheet at: 'B2') equals: 4.
			self assert: sheet workbook compute computedCount equals: 2.
			self assert: (sheet at: 'B3') equals: each * 2 + 4 ]
]

{ #category : 'tests' }
XLSXComputedResultTest >> testDateWithoutYear [
	"The year is the one of the host, also where a formula computes with the text."

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="A1"><f>DATEVALUE("3-Apr")</f></c><c r="B1"><f>VALUE("4/3")</f></c><c r="C1"><f>"4/3"+0</f></c></row>'.
	self compute: sheet workbook at: '2019-10-25T12:00:00+00:00'.
	#( 'A1' 'B1' 'C1' ) do: [ :each | self assert: (sheet at: each) equals: 43558 ]
]

{ #category : 'tests' }
XLSXComputedResultTest >> testDateWithoutYearSince1904 [

	| workbook |
	workbook := XLSXBookFixture new
		            prologue: '<workbookPr date1904="1"/>';
		            rows: '<row r="1"><c r="A1"><f>DATEVALUE("3-Apr")</f></c></row>';
		            workbook.
	self compute: workbook at: '2019-10-25T12:00:00+00:00'.
	self assert: (workbook sheets first at: 'A1') equals: 43558 - 1462
]

{ #category : 'tests' }
XLSXComputedResultTest >> testDependentsOfNewFormula [

	| sheet |
	sheet := self newSheet.
	sheet
		at: 'A1' put: 1;
		at: 'B1' putFormula: 'A1+1'.
	sheet workbook compute.
	sheet at: 'C1' putFormula: 'B1+1'.
	sheet workbook compute.
	sheet at: 'A1' put: 5.
	self assert: sheet workbook compute computedCount equals: 2.
	self assert: (sheet at: 'C1') equals: 7
]

{ #category : 'tests' }
XLSXComputedResultTest >> testErrors [
	"The first versions of the format do not have the later errors."

	self assert: '1/0' isWritten: ' t="e"><f>{1}</f><v>#DIV/0!</v>'.
	self assert: '_xlfn._xlws.FILTER(A2:A3,A2:A3=1)' isWritten: ' t="e"><f>{1}</f><v>#VALUE!</v>'
]

{ #category : 'tests' }
XLSXComputedResultTest >> testExcelComputesWhatIsMissing [
	"No edit took these results away. When the formula goes away, the results are complete."

	| workbook |
	#( '' 'fullCalcOnLoad="1"' ) do: [ :each |
			workbook := self workbookWithRows: '<row r="1"><c r="A1"><f>FOO()</f></c><c r="B1"><f>1+1</f></c></row>' settings: each.
			self deny: workbook compute isComplete.
			self assert: workbook needsCalculation.
			self assert: (self reread: workbook) hasOldResults.
			workbook sheets first at: 'A1' put: 1.
			self assert: workbook compute isComplete.
			self deny: (self reread: workbook) hasOldResults ]
]

{ #category : 'tests' }
XLSXComputedResultTest >> testExcelNeedNotComputeAgain [

	| sheet |
	sheet := self newSheet.
	sheet at: 'A1' putFormula: '1+1'.
	self assert: sheet workbook needsCalculation.
	self assert: sheet workbook compute isComplete.
	self deny: sheet workbook needsCalculation.
	self deny: ((self textOf: 'xl/workbook.xml' in: sheet workbook) includesSubstring: 'fullCalcOnLoad').
	sheet at: 'A2' putFormula: 'FOO()'.
	sheet workbook compute.
	self assert: sheet workbook needsCalculation.
	self assert: ((self textOf: 'xl/workbook.xml' in: sheet workbook) includesSubstring: 'fullCalcOnLoad')
]

{ #category : 'tests' }
XLSXComputedResultTest >> testHiddenRow [
	"Only the formulas that leave out the row, and those that read them, are computed again."

	| sheet row |
	sheet := self newSheet.
	sheet addRows: #( #( 2 ) #( 3 ) ).
	sheet
		at: 'B1' putFormula: 'SUBTOTAL(109,A1:A2)';
		at: 'C1' putFormula: 'B1+1';
		at: 'D1' putFormula: 'AGGREGATE(9,5,A1:A2)';
		at: 'E1' putFormula: 'SUBTOTAL(109,A1:A1)';
		at: 'F1' putFormula: 'SUM(A1:A2)'.
	sheet workbook compute.
	row := sheet rowAt: 2.
	row attributeAt: #hidden put: 0.
	row attributeAt: #ht put: 20.
	self assert: sheet workbook compute computedCount equals: 0.
	{
		(1 -> 2).
		(nil -> 5).
		(true -> 2) } do: [ :each |
			row attributeAt: #hidden put: each key.
			self assert: (sheet at: 'B1') equals: nil.
			self assert: (sheet at: 'E1') equals: 2.
			self assert: sheet workbook compute computedCount equals: 3.
			self assert: (#( 'B1' 'C1' 'D1' 'F1' ) collect: [ :address | sheet at: address ]) equals: {
					each value.
					(each value + 1).
					each value.
					5 } ]
]

{ #category : 'tests' }
XLSXComputedResultTest >> testLogical [

	self assert: '1=1' isWritten: ' t="b"><f>{1}</f><v>1</v>'
]

{ #category : 'tests' }
XLSXComputedResultTest >> testMovedCells [
	"Rows, columns and sheets may move between two computations."

	| sheet |
	sheet := self newSheet.
	sheet
		at: 'A1' put: 1;
		at: 'A2' put: 2;
		at: 'A3' putFormula: 'SUM(A1:A2)'.
	sheet workbook compute.
	sheet insertRows: 1 before: 2.
	sheet insertColumns: 1 before: 1.
	sheet at: 'B2' put: 10.
	sheet workbook renameSheet: sheet to: 'Other name'.
	self assertEmpty: sheet workbook compute notComputed.
	self assert: (sheet at: 'B4') equals: 13.
	self assert: ((self rereadSheet: sheet) at: 'B4') equals: 13
]

{ #category : 'tests' }
XLSXComputedResultTest >> testNumbers [

	self assert: '3*4' isWritten: '><f>{1}</f><v>12</v>'.
	self assert: '1/4' isWritten: '><f>{1}</f><v>0.25</v>'.
	self assert: '0.1+0.2' isWritten: '><f>{1}</f><v>0.30000000000000004</v>'.
	self assert: '-0.0*1' isWritten: '><f>{1}</f><v>0</v>'.
	self assert: 'A2' isWritten: '><f>{1}</f><v>0</v>'.
	self assert: '2^60' isWritten: '><f>{1}</f><v>1.152921504606847e18</v>'
]

{ #category : 'tests' }
XLSXComputedResultTest >> testOldResults [
	"The program that wrote the file left the computation to Excel."

	#( 'fullCalcOnLoad="1"' 'fullCalcOnLoad="true"' 'calcCompleted="0"' 'calcCompleted="false"' ) do: [ :each |
			| workbook |
			workbook := self workbookWithRows: '<row r="1"><c r="A1"><f>1+1</f><v>0</v></c></row>' settings: each.
			self assert: workbook hasOldResults.
			self assert: workbook compute isWhole.
			self assert: (workbook sheets first at: 'A1') equals: 2.
			self deny: workbook compute isWhole ]
]

{ #category : 'tests' }
XLSXComputedResultTest >> testOtherBytesStay [
	"The attributes of the cell and of the formula, and the elements that this library does not know."

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="1"  spans="1:3"><c r="A1"><v>1.0</v></c><c  r="B1" s="0" ph="1"><f ca="1" >A1*2</f><v>7</v><extLst><ext uri="x"/></extLst></c><c r="C1" ><v>1.50</v></c></row>'.
	sheet at: 'A1' put: 4.
	sheet workbook compute.
	self
		assert: (self rowsOf: (self rereadSheet: sheet))
		equals:
		'<row r="1"  spans="1:3"><c r="A1"><v>4</v></c><c  r="B1" s="0" ph="1"><f ca="1" >A1*2</f><v>8</v><extLst><ext uri="x"/></extLst></c><c r="C1" ><v>1.50</v></c></row>'
]

{ #category : 'tests' }
XLSXComputedResultTest >> testOtherTextInTheFile [
	"The type of the result stays, and only its text changes."

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="A1"><v>1</v></c><c r="B1" t="str"><f>"n"&amp;A1</f><v>n1</v></c><c r="C1" t="e"><f>IF(A1=1,NA(),1/0)</f><v>#N/A</v></c></row>'.
	sheet at: 'A1' put: 2.
	sheet workbook compute.
	self
		assert: (self rowsOf: (self rereadSheet: sheet))
		equals:
		'<row r="1"><c r="A1"><v>2</v></c><c r="B1" t="str"><f>"n"&amp;A1</f><v>n2</v></c><c r="C1" t="e"><f>IF(A1=1,NA(),1/0)</f><v>#DIV/0!</v></c></row>'
]

{ #category : 'tests' }
XLSXComputedResultTest >> testReaderSeesTheValueOfTheFile [
	"A cell cannot hold the text, so the first computation finds the same as the next one."

	| sheet |
	sheet := self newSheet.
	sheet
		at: 'A1' putFormula: 'REPT("abcd",8191)&"abcd"';
		at: 'B1' putFormula: 'IFERROR(LEN(A1),-99)+C1';
		at: 'C1' put: 0;
		at: 'A2' putFormula: '_xlfn._xlws.FILTER(C1:C2,C1:C2=1)';
		at: 'B2' putFormula: 'ERROR.TYPE(A2)+C1'.
	sheet workbook compute.
	self assert: (sheet at: 'B1') equals: -99.
	self assert: (sheet at: 'B2') equals: 3.
	sheet at: 'C1' put: 2.
	sheet workbook compute.
	self assert: (sheet at: 'B1') equals: -97.
	self assert: sheet workbook computeAll isComplete.
	self assert: (sheet at: 'B1') equals: -97.
	self assert: (sheet at: 'B2') equals: 5
]

{ #category : 'tests' }
XLSXComputedResultTest >> testReadersOfCellsWithoutResult [
	"The file has results that another program computed from cells that have none in the file."

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="A1"><f t="array" ref="A1:A2">{1;2}</f><v>1</v></c><c r="B1"><f>A2+1</f><v>1</v></c><c r="C1"><f>B1+1</f><v>2</v></c><c r="D1"><f>2+2</f></c><c r="E1"><f>D1+1</f><v>1</v></c><c r="F1"><f>3+3</f><v>7</v></c></row>'.
	self assert: sheet workbook compute computedCount equals: 5.
	self assert: (#( 'A1' 'A2' 'B1' 'C1' 'D1' 'E1' 'F1' ) collect: [ :each | sheet at: each ]) equals: #( 1 2 3 4 4 5 7 ).
	self assert: sheet workbook compute computedCount equals: 0
]

{ #category : 'tests' }
XLSXComputedResultTest >> testResultsAreNoLongerOldInTheFile [
	"The next program need not compute all again. The other settings stay."

	| workbook |
	workbook := self
		            workbookWithRows: '<row r="1"><c r="A1"><f>1+1</f><v>0</v></c></row>'
		            settings: 'calcId="9" calcCompleted="0" iterateCount="5" fullCalcOnLoad="1"'.
	workbook compute.
	self assert: ((self textOf: 'xl/workbook.xml' in: workbook) includesSubstring: '<calcPr calcId="9" iterateCount="5"/>').
	self deny: (self reread: workbook) hasOldResults
]

{ #category : 'tests' }
XLSXComputedResultTest >> testSameHost [
	"Two computations with the same time and the same random numbers can be compared."

	| sheet results |
	sheet := self sheetWithRows: '<row r="1"><c r="A1"><f>NOW()-TODAY()</f><v>1</v></c><c r="B1"><f>RAND()</f><v>2</v></c></row>'.
	results := (1 to: 2) collect: [ :each |
			           self compute: sheet workbook at: '2024-02-28T06:00:00+00:00'.
			           {
				           (sheet at: 'A1').
				           (sheet at: 'B1') } ].
	self assert: results first first equals: 0.25.
	self assert: results first equals: results last
]

{ #category : 'tests' }
XLSXComputedResultTest >> testSheetAddedAfterTheFormula [

	| sheet |
	sheet := self newSheet.
	sheet at: 'A1' putFormula: 'IFERROR(Later!A1+1,-1)'.
	sheet workbook compute.
	self assert: (sheet at: 'A1') equals: -1.
	(sheet workbook addSheetNamed: 'Later') at: 'A1' put: 4.
	sheet workbook compute.
	self assert: (sheet at: 'A1') equals: 5
]

{ #category : 'tests' }
XLSXComputedResultTest >> testSheetAddedToAFile [
	"Nobody looked at the formulas before the sheet was there."

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="A1"><f>IFERROR(Later!A1+1,-1)</f><v>-1</v></c><c r="B1"><f>A1+1</f><v>0</v></c><c r="C1"><f>1+1</f><v>9</v></c></row>'.
	sheet workbook addSheetNamed: 'Later'.
	self assert: sheet workbook compute computedCount equals: 2.
	self assert: (#( 'A1' 'B1' 'C1' ) collect: [ :each | sheet at: each ]) equals: #( 1 2 9 )
]

{ #category : 'tests' }
XLSXComputedResultTest >> testText [

	self assert: '"a &amp; b"' isWritten: ' t="str"><f>{1}</f><v>a &amp; b</v>'.
	self assert: '""' isWritten: ' t="str"><f>{1}</f><v></v>'.
	self assert: 'CHAR(7)' isWritten: ' t="str"><f>{1}</f><v>_x0007_</v>'.
	self assert: 'REPT("abcd",8191)&amp;"abcd"' isWritten: ' t="e"><f>{1}</f><v>#VALUE!</v>'
]

{ #category : 'tests' }
XLSXComputedResultTest >> testTimeOfTheClock [
	"Midnight may come while the test runs."

	| sheet first last |
	sheet := self sheetWithRows: '<row r="1"><c r="A1"><f>TODAY()</f><v>1</v></c></row>'.
	first := XLSXCalendar new numberForDate: Date today.
	sheet workbook compute.
	last := XLSXCalendar new numberForDate: Date today.
	self assert: ((sheet at: 'A1') between: first and: last)
]

{ #category : 'tests' }
XLSXComputedResultTest >> testTypeOfResultChanges [

	| sheet |
	sheet := self sheetWithRows: '<row r="1"><c r="A1"><v>1</v></c><c r="B1" t="str"><f>IF(A1=1,"one",A1)</f><v>one</v></c></row>'.
	sheet at: 'A1' put: 2.
	sheet workbook compute.
	self
		assert: (self rowsOf: (self rereadSheet: sheet))
		equals: '<row r="1"><c r="A1"><v>2</v></c><c r="B1"><f>IF(A1=1,"one",A1)</f><v>2</v></c></row>'
]

{ #category : 'tests' }
XLSXComputedResultTest >> testVolatileFunction [
	"The time went on, so the formula and those that read it are computed each time."

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="A1"><f>TODAY()</f><v>1</v></c><c r="B1"><f>A1+1</f><v>2</v></c><c r="C1"><f>1+1</f><v>2</v></c></row>'.
	self assert: (self compute: sheet workbook at: '2024-02-28T23:59:59+00:00') computedCount equals: 2.
	self assert: (sheet at: 'B1') equals: 45351.
	self assert: (self compute: sheet workbook at: '2024-02-29T00:00:00+00:00') computedCount equals: 2.
	self assert: (sheet at: 'B1') equals: 45352
]

{ #category : 'tests' }
XLSXComputedResultTest >> testVolatileFunctionAfterUnknownCells [
	"Nobody can know the cells of the first function. The second one is found nevertheless."

	#( 'OFFSET(A1,0,0)+TODAY()' 'INDIRECT("A1")+TODAY()' 'Unknown+TODAY()' 'A1+INDIRECT("A2")+Today' ) do: [ :each |
			| sheet |
			sheet := (XLSXBookFixture new
				          rows:
					          ('<row r="1"><c r="A1"><v>4</v></c><c r="B1"><f>{1}</f><v>9</v></c><c r="C1"><f>B1+1</f><v>10</v></c></row>'
						           format: { each });
				          epilogue:
					          '<definedNames><definedName name="Today">INDIRECT("A2")+TODAY()</definedName><definedName name="Unknown">OFFSET(Sheet1!$A$1,0,0)</definedName></definedNames>';
				          workbook) sheets first.
			self assert: (self compute: sheet workbook at: '2024-02-28T12:00:00+00:00') computedCount equals: 2.
			self assert: (sheet at: 'B1') equals: 45354 ]
]

{ #category : 'support' }
XLSXComputedResultTest >> workbookWithRows: aString settings: anotherString [
	"With these attributes for the computation."

	^ XLSXBookFixture new
		  rows: aString;
		  epilogue: ('<calcPr {1}/>' format: { anotherString });
		  workbook
]
