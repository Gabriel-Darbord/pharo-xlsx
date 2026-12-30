"
I test that a workbook gives its formulas, names, tables and rows to the engine as they are.
"
Class {
	#name : 'XLSXComputationTest',
	#superclass : 'XLSXTestCase',
	#category : 'XLSX-Computation-Tests',
	#package : 'XLSX-Computation-Tests'
}

{ #category : 'support' }
XLSXComputationTest >> assert: aFormula inRows: aString gives: aValue [
	"The formula goes into the cell Z99."

	| sheet |
	sheet := self sheetWithRows: aString.
	sheet at: 'Z99' putFormula: aFormula.
	self assertEmpty: sheet workbook compute notComputed.
	self assert: (sheet at: 'Z99') equals: aValue
]

{ #category : 'support' }
XLSXComputationTest >> rowsWithAHiddenOne [

	^ '<row r="1"><c r="A1" t="str"><v>1</v></c></row><row r="2" hidden="1"><c r="A2"><v>2</v></c></row><row r="3"><c r="A3"><v>4</v></c></row><row r="4"><c r="A4"><f>SUBTOTAL(9,A1:A3)</f></c></row><row r="5"><c r="A5"><f>SUBTOTAL(109,A1:A3)</f></c></row>'
]

{ #category : 'tests' }
XLSXComputationTest >> testArrayFormula [
	"A cell of the area that the file does not have is made."

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="A1"><v>1</v></c><c r="B1"><f t="array" ref="B1:B3">A1:A3*2</f></c></row><row r="2"><c r="A2"><v>2</v></c></row><row r="3"><c r="A3"><v>3</v></c><c r="B3"/></row>'.
	sheet workbook compute.
	self assert: (#( 'B1' 'B2' 'B3' ) collect: [ :each | (self rereadSheet: sheet) at: each ]) equals: #( 2 4 6 ).
	self
		assert: (self rowsOf: (self rereadSheet: sheet))
		equals:
		'<row r="1"><c r="A1"><v>1</v></c><c r="B1"><f t="array" ref="B1:B3">A1:A3*2</f><v>2</v></c></row><row r="2"><c r="A2"><v>2</v></c><c r="B2"><v>4</v></c></row><row r="3"><c r="A3"><v>3</v></c><c r="B3"><v>6</v></c></row>'
]

{ #category : 'tests' }
XLSXComputationTest >> testChartSheetHasAPlace [
	"A sheet without cells counts in a reference to several sheets."

	| workbook |
	workbook := XLSXBookFixture new
		            sheet: 'First' with: '<sheetData><row r="1"><c r="A1"><v>1</v></c></row></sheetData>';
		            sheet: 'Second' with: '<sheetData/>';
		            sheet: 'Third'
		            with:
			            '<sheetData><row r="1"><c r="A1"><v>4</v></c><c r="B1"><f>SUM(First:Third!A1)+SHEET()</f></c></row></sheetData>';
		            part: 'xl/_rels/workbook.xml.rels' contents: (XLSXBookFixture new relationships: {
						             ('worksheet' -> 'worksheets/sheet1.xml').
						             ('chartsheet' -> 'worksheets/sheet2.xml').
						             ('worksheet' -> 'worksheets/sheet3.xml') });
		            workbook.
	self assertEmpty: workbook compute notComputed.
	self assert: ((workbook sheetNamed: 'Third') at: 'B1') equals: 8
]

{ #category : 'tests' }
XLSXComputationTest >> testCircleWithIteration [

	| workbook |
	workbook := XLSXBookFixture new
		            rows: '<row r="1"><c r="A1"><v>8</v></c><c r="B1"><f>(A1+B1)/2</f></c></row>';
		            epilogue: '<calcPr iterate="1" iterateCount="200" iterateDelta="1E-9"/>';
		            workbook.
	self assertEmpty: workbook compute notComputed.
	self assert: (workbook sheets first at: 'B1') closeTo: 8 precision: 1.0e-6
]

{ #category : 'tests' }
XLSXComputationTest >> testDates [

	self assert: 'YEAR(A1)' inRows: '<row r="1"><c r="A1"><v>45292</v></c></row>' gives: 2024.
	self assert: 'YEAR(A1)' inRows: '<row r="1"><c r="A1" t="d"><v>2024-01-01T12:00:00</v></c></row>' gives: 2024
]

{ #category : 'tests' }
XLSXComputationTest >> testDatesSince1904 [

	| workbook |
	workbook := XLSXBookFixture new
		            prologue: '<workbookPr date1904="1"/>';
		            formats: #( 'yyyy-mm-dd' );
		            rows:
			            '<row r="1"><c r="A1" s="1"><f>DATE(2024,1,31)</f></c><c r="B1"><f>YEAR(A1)</f></c><c r="C1"><f>A1+0</f></c></row>';
		            workbook.
	self assertEmpty: workbook compute notComputed.
	self assert: (workbook sheets first at: 'A1') asDate printString equals: '31 January 2024'.
	self assert: (workbook sheets first at: 'B1') equals: 2024.
	self assert: (workbook sheets first at: 'C1') equals: 43860
]

{ #category : 'tests' }
XLSXComputationTest >> testEmptyWorkbook [

	self assert: self newSheet workbook compute isComplete
]

{ #category : 'tests' }
XLSXComputationTest >> testFilteredRows [
	"SUBTOTAL with 9 leaves out the rows that a filter hides."

	| sheet |
	sheet := (self workbookWith:
		          ('<sheetData>{1}</sheetData><autoFilter ref="A1:A3"><filterColumn colId="0"><filters><filter val="4"/></filters></filterColumn></autoFilter>'
			           format: { self rowsWithAHiddenOne })) sheets first.
	sheet workbook compute.
	self assert: (sheet at: 'A4') equals: 4.
	self assert: (sheet at: 'A5') equals: 4
]

{ #category : 'tests' }
XLSXComputationTest >> testFilteredRowsOfTable [

	| workbook |
	workbook := XLSXBookFixture new
		            sheet: 'Data'
		            with:
			            ('<sheetData>{1}</sheetData><tableParts count="1"><tablePart r:id="rId1"/></tableParts>' format:
					             { self rowsWithAHiddenOne });
		            relationshipsOfSheet: 1 are: { ('table' -> '../tables/table1.xml') };
		            part: 'xl/tables/table1.xml'
		            type: 'openxmlformats-officedocument.spreadsheetml.table+xml'
		            contents:
			            '<table xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" id="1" name="T" displayName="T" ref="A1:A3"><autoFilter ref="A1:A3"><filterColumn colId="0"/></autoFilter><tableColumns count="1"><tableColumn id="1" name="1"/></tableColumns></table>';
		            workbook.
	workbook compute.
	self assert: (workbook sheets first at: 'A4') equals: 4
]

{ #category : 'tests' }
XLSXComputationTest >> testFormulaText [
	"Also the formula of a cell that has its result from the file."

	self assert: 'FORMULATEXT(A1)' inRows: '<row r="1"><c r="A1"><f>1+2</f><v>3</v></c></row>' gives: '=1+2'.
	self assert: 'ISFORMULA(A1)' inRows: '<row r="1"><c r="A1"><f>1+2</f><v>3</v></c></row>' gives: true.
	self assert: 'ISFORMULA(A1)' inRows: '<row r="1"><c r="A1"><v>3</v></c></row>' gives: false
]

{ #category : 'tests' }
XLSXComputationTest >> testHiddenRows [
	"SUBTOTAL with 9 takes a hidden row, and with 109 it does not."

	| sheet |
	sheet := self sheetWithRows: self rowsWithAHiddenOne.
	sheet workbook compute.
	self assert: (sheet at: 'A4') equals: 6.
	self assert: (sheet at: 'A5') equals: 4
]

{ #category : 'tests' }
XLSXComputationTest >> testNames [
	"A name of a sheet comes before one of the workbook. A relative one counts from the cell A1."

	| workbook |
	workbook := XLSXBookFixture new
		            rows:
			            '<row r="1"><c r="A1"><v>5</v></c><c r="B1"><f>Rate*10</f></c></row><row r="2"><c r="B2"><f>Above+1</f></c></row>';
		            rows: '<row r="1"><c r="B1"><f>Rate*10</f></c><c r="C1"><f>Twice(4)</f></c></row>';
		            epilogue:
			            '<definedNames><definedName name="Rate">Sheet1!$A$1</definedName><definedName name="Rate" localSheetId="1">7</definedName><definedName name="Above">Sheet1!A1048576</definedName><definedName name="Twice">_xlfn.LAMBDA(_xlpm.x,_xlpm.x*2)</definedName></definedNames>';
		            workbook.
	self assertEmpty: workbook compute notComputed.
	self assert: (workbook sheets first at: 'B1') equals: 50.
	self assert: (workbook sheets first at: 'B2') equals: 51.
	self assert: (workbook sheets second at: 'B1') equals: 70.
	self assert: (workbook sheets second at: 'C1') equals: 8
]

{ #category : 'tests' }
XLSXComputationTest >> testOldFormulaTakesTheCellOfItsRow [
	"A formula that is no array formula gives one value."

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="A1"><v>1</v></c></row><row r="2"><c r="A2"><v>2</v></c><c r="B2"><f>A1:A2*10</f></c></row>'.
	sheet workbook compute.
	self assert: (sheet at: 'B2') equals: 20.
	self assert: (sheet at: 'B3') equals: nil
]

{ #category : 'tests' }
XLSXComputationTest >> testOtherValues [

	| rows |
	rows := '<row r="1"><c r="A1" t="b"><v>1</v></c><c r="B1" t="e"><v>#N/A</v></c><c r="C1" t="inlineStr"><is><t>a_x000A_b</t></is></c><c r="D1"/><c r="E1"><v/></c></row>'.
	self assert: 'IF(A1,"yes","no")' inRows: rows gives: 'yes'.
	self assert: 'ISNA(B1)' inRows: rows gives: true.
	self assert: 'LEN(C1)' inRows: rows gives: 3.
	self assert: 'ISBLANK(D1)' inRows: rows gives: true.
	self assert: 'ISBLANK(E1)' inRows: rows gives: true.
	self assert: 'B1' inRows: rows gives: (XLSXErrorValue code: '#N/A')
]

{ #category : 'tests' }
XLSXComputationTest >> testSharedFormula [

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="A1"><v>1</v></c><c r="B1"><f t="shared" ref="B1:B3" si="0">A1+$A$1</f></c></row><row r="2"><c r="A2"><v>2</v></c><c r="B2"><f t="shared" si="0"/></c></row><row r="3"><c r="A3"><v>3</v></c><c r="B3"><f t="shared" si="0"/></c></row>'.
	sheet workbook compute.
	self assert: (#( 'B1' 'B2' 'B3' ) collect: [ :each | sheet at: each ]) equals: #( 2 3 4 )
]

{ #category : 'tests' }
XLSXComputationTest >> testSubtotalLeavesOutAnother [
	"One of them has its result from the file."

	self
		assert: 'SUBTOTAL(9,A1:A3)'
		inRows:
		'<row r="1"><c r="A1"><v>1</v></c></row><row r="2"><c r="A2"><v>2</v></c></row><row r="3"><c r="A3"><f>SUBTOTAL(9,A1:A2)</f><v>3</v></c></row>'
		gives: 3
]

{ #category : 'tests' }
XLSXComputationTest >> testTable [

	| sheet |
	sheet := self newSheet.
	sheet addRows: #( #( 'Fruit' 'Price' ) #( 'Pear' 3 ) #( 'Fig' 4 ) ).
	sheet addTableNamed: 'Sales' area: 'A1:B3'.
	sheet at: 'D1' putFormula: 'SUM(Sales[Price])'.
	sheet at: 'D3' putFormula: 'Sales[[#This Row],[Price]]*2'.
	self assertEmpty: sheet workbook compute notComputed.
	self assert: (sheet at: 'D1') equals: 7.
	self assert: (sheet at: 'D3') equals: 8
]
