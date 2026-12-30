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

	| workbook |
	workbook := XLSXBookFixture new
		            rows: '<row r="1"><c r="A1"><f>1+1</f><v>0</v></c></row>';
		            epilogue: '<calcPr fullCalcOnLoad="1"/>';
		            workbook.
	self assert: workbook hasOldResults.
	self assert: workbook compute isWhole.
	self assert: (workbook sheets first at: 'A1') equals: 2.
	self deny: workbook compute isWhole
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
XLSXComputedResultTest >> testText [

	self assert: '"a &amp; b"' isWritten: ' t="str"><f>{1}</f><v>a &amp; b</v>'.
	self assert: '""' isWritten: ' t="str"><f>{1}</f><v></v>'.
	self assert: 'CHAR(7)' isWritten: ' t="str"><f>{1}</f><v>_x0007_</v>'.
	self assert: 'REPT("abcd",8191)&amp;"abcd"' isWritten: ' t="e"><f>{1}</f><v>#VALUE!</v>'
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
	self assert: sheet workbook compute computedCount equals: 2.
	self assert: (sheet at: 'B1') equals: (XLSXCalendar new numberForDate: Date today) + 1.
	self assert: sheet workbook compute computedCount equals: 2
]
