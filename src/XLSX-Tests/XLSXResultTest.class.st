"
I test which results of formulas an edit removes.
"
Class {
	#name : 'XLSXResultTest',
	#superclass : 'XLSXTestCase',
	#category : 'XLSX-Tests-Editing',
	#package : 'XLSX-Tests',
	#tag : 'Editing'
}

{ #category : 'tests' }
XLSXResultTest >> chainRows [
	"B1 depends on A1, C1 on B1, D1 on E1, and all have a result."

	^ '<row r="1"><c r="A1"><v>1</v></c><c r="B1"><f>A1*2</f><v>2</v></c><c r="C1" t="str"><f>"x"&amp;B1</f><v>x2</v></c><c r="D1"><f>E1+1</f><v>1</v></c></row>'
]

{ #category : 'tests' }
XLSXResultTest >> testAsksForACalculationOnlyWhenAResultIsMissing [

	| workbook copy |
	workbook := self workbookWithRows: self chainRows.
	workbook sheets first at: 'Z1' put: 5.
	copy := self reread: workbook.
	self assert: (copy document root elementNamed: #calcPr) isNil.
	self deny: (workbook package partNamed: 'xl/workbook.xml') isChanged.
	workbook sheets first at: 'E1' put: 5.
	copy := self reread: workbook.
	self assert: ((copy document root elementNamed: #calcPr) booleanAt: #fullCalcOnLoad)
]

{ #category : 'tests' }
XLSXResultTest >> testFollowsAFormulaThatWasPut [

	| sheet |
	sheet := self sheetWithRows: self chainRows.
	sheet
		at: 'A1' put: 5;
		at: 'E1' putFormula: 'F1'.
	self assert: (sheet at: 'D1') isNil.
	sheet at: 'F1' put: 1.
	self assert: (sheet at: 'E1') isNil
]

{ #category : 'tests' }
XLSXResultTest >> testFollowsOtherSheetsNamesAndTables [

	| workbook values |
	workbook := (XLSXBookFixture new
		             sheet: 'Data'
		             with:
			             '<sheetData><row r="1"><c r="A1" t="str"><v>h</v></c></row><row r="2"><c r="A2"><v>1</v></c></row></sheetData>';
		             rows:
			             '<row r="1"><c r="A1"><f>Data!A2</f><v>1</v></c><c r="B1"><f>Total</f><v>1</v></c><c r="C1"><f>SUM(Tab[h])</f><v>1</v></c><c r="D1"><f>SUM(Data:Sheet2!A2)</f><v>1</v></c><c r="E1"><f>A2</f><v>1</v></c><c r="F1"><f>INDIRECT("A"&amp;1)</f><v>1</v></c><c r="G1"><f>Unknown</f><v>1</v></c><c r="H1"><f>SUM(data!A:A)</f><v>1</v></c></row>';
		             epilogue:
			             '<definedNames><definedName name="Total">SUM(Part)</definedName><definedName name="Part">Data!$A$2</definedName></definedNames>';
		             part: 'xl/worksheets/_rels/sheet1.xml.rels'
		             contents:
			             '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/table" Target="../tables/table1.xml"/></Relationships>';
		             part: 'xl/tables/table1.xml'
		             contents:
			             '<table displayName="Tab" ref="A1:A2"><tableColumns count="1"><tableColumn id="1" name="h"/></tableColumns></table>')
		            workbook.
	workbook sheets first at: 'A2' put: 7.
	values := (workbook sheets second rowAt: 1) values.
	self assert: values equals: #( nil nil nil nil 1 nil nil nil )
]

{ #category : 'tests' }
XLSXResultTest >> testFollowsSharedFormulas [

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="B1"><f t="shared" ref="B1:B2" si="0">A1*2</f><v>2</v></c></row><row r="2"><c r="B2"><f t="shared" si="0"/><v>4</v></c></row>'.
	sheet at: 'A2' put: 3.
	self assert: (sheet at: 'B1') equals: 2.
	self assert: (sheet at: 'B2') isNil
]

{ #category : 'tests' }
XLSXResultTest >> testRemovesAllTheResultsOfAnArrayFormula [

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="A1"><f t="array" ref="A1:A2">B1:B2</f><v>1</v></c><c r="B1"><v>1</v></c><c r="C1"><f>A2</f><v>1</v></c></row><row r="2"><c r="A2"><v>1</v></c></row>'.
	sheet at: 'B1' put: 2.
	self assert: (sheet at: 'A2') isNil.
	self assert: (sheet at: 'A1') isNil.
	self assert: (sheet at: 'C1') isNil
]

{ #category : 'tests' }
XLSXResultTest >> testRemovesTheOrderOfTheCalculation [

	| fixture workbook |
	fixture := XLSXBookFixture new
		           rows: self chainRows;
		           part: 'xl/calcChain.xml' contents: '<calcChain/>';
		           part: 'xl/_rels/workbook.xml.rels'
		           contents:
			           '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/calcChain" Target="calcChain.xml"/></Relationships>'.
	workbook := fixture workbook.
	workbook sheets first at: 'A1' put: 1.
	self assert: ((self reread: workbook) package partNamed: 'xl/calcChain.xml') isNotNil.
	workbook sheets first at: 'B1' put: 1.
	workbook := self reread: workbook.
	self assert: (workbook package partNamed: 'xl/calcChain.xml') isNil.
	self assertEmpty: (workbook part relationships ofType: 'calcChain')
]

{ #category : 'tests' }
XLSXResultTest >> testRemovesTheResultsThatMayBeWrong [

	| sheet |
	sheet := self sheetWithRows: self chainRows.
	sheet at: 'A1' put: 5.
	self assert: (sheet rowAt: 1) values equals: #( 5 nil nil 1 ).
	self
		assert: (self rowsOf: sheet)
		equals:
		'<row r="1"><c r="A1"><v>5</v></c><c r="B1"><f>A1*2</f></c><c r="C1"><f>"x"&amp;B1</f></c><c r="D1"><f>E1+1</f><v>1</v></c></row>'
]

{ #category : 'tests' }
XLSXResultTest >> testRowsDoGivesNoOldResult [

	| workbook values |
	workbook := XLSXBookFixture new
		            rows: '';
		            rows: '<row r="1"><c r="A1"><f>Sheet1!A1</f><v>1</v></c></row>';
		            workbook.
	workbook sheets first at: 'A1' put: 2.
	workbook sheets second rowsDo: [ :row | values := row values ].
	self assert: values equals: #( nil )
]
