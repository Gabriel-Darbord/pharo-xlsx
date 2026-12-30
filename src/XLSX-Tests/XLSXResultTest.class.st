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

{ #category : 'private' }
XLSXResultTest >> assert: aFormula names: names dependsOn: cells notOn: others [
	"Edit one cell of a new copy at a time, and see whether the formula in H20 loses its result, also in the file."

	cells do: [ :each |
			self
				assert: aFormula
				names: names
				losesItsResult: true
				after: each ].
	others do: [ :each |
			self
				assert: aFormula
				names: names
				losesItsResult: false
				after: each ]
]

{ #category : 'private' }
XLSXResultTest >> assert: aFormula names: names losesItsResult: aBoolean after: anAddress [

	| workbook copy |
	workbook := XLSXBookFixture new
		            rows: ('<row r="20"><c r="H20"><f>{1}</f><v>1</v></c></row>' format: { aFormula });
		            epilogue: ('<definedNames>{1}</definedNames>' format: { names });
		            workbook.
	workbook sheets first at: anAddress put: 777.
	copy := self reread: workbook.
	self assert: anAddress -> (copy sheets first at: 'H20') isNil equals: anAddress -> aBoolean.
	self assert: anAddress -> (copy document root elementNamed: #calcPr) isNotNil equals: anAddress -> aBoolean
]

{ #category : 'tests' }
XLSXResultTest >> chainRows [
	"B1 depends on A1, C1 on B1, D1 on E1, and all have a result."

	^ '<row r="1"><c r="A1"><v>1</v></c><c r="B1"><f>A1*2</f><v>2</v></c><c r="C1" t="str"><f>"x"&amp;B1</f><v>x2</v></c><c r="D1"><f>E1+1</f><v>1</v></c></row>'
]

{ #category : 'private' }
XLSXResultTest >> namesThatUse: aPattern last: aString [
	"The names nm_1 to nm_41. Each uses the next one as the pattern says, and the last one is the string."

	^ String streamContents: [ :stream |
			  1 to: 41 do: [ :each |
					  stream << ('<definedName name="nm_{1}">{2}</definedName>' format: {
							   each.
							   (each = 41
								    ifTrue: [ aString ]
								    ifFalse: [ aPattern format: { ('nm_' , (each + 1) asString) } ]) }) ] ]
]

{ #category : 'private' }
XLSXResultTest >> sheetWithCrossingArrays: aNumber [
	"The array of each row in the column C also fills all the rows below it."

	^ self sheetWithRows: (String streamContents: [ :stream |
				   1 to: aNumber do: [ :row |
						   stream
						   <<
							   ('<row r="{1}"><c r="C{1}"><f t="array" ref="C{1}:C{2}">$B$1*A{1}</f><v>2</v></c><c r="D{1}"><v>{1}</v></c></row>'
								    format: {
										    row.
										    (aNumber + 1) }) ].
				   stream << ('<row r="{1}"><c r="C{1}"><v>2</v></c></row>' format: { (aNumber + 1) }) ])
]

{ #category : 'private' }
XLSXResultTest >> sheetWithShared: aFormula inRows: aNumber [
	"The cells of the column H share the formula, and each has a result."

	^ self sheetWithRows: (String streamContents: [ :stream |
				   1 to: aNumber do: [ :row |
						   stream << ('<row r="{1}"><c r="H{1}">{2}<v>1</v></c></row>' format: {
								    row.
								    (row = 1
									     ifTrue: [
											     '<f t="shared" si="0" ref="H1:H{1}">{2}</f>' format: {
													     aNumber.
													     aFormula } ]
									     ifFalse: [ '<f t="shared" si="0"/>' ]) }) ] ])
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
XLSXResultTest >> testExtendsTheCellsThatSUMIFAdds [
	"Excel gives the third argument the size of the first."

	#( 'SUMIF(A1:A3,"&gt;0",C1)' 'AVERAGEIF(A1:A3,"&gt;0",C1)' 'IF(TRUE,SUMIF(A1:A3,MAX(1,2),C1:C2),0)'
	   'SUMIF(A1:A3,1, C1 )' 'SUMIF($A$1:$A$3,1,Sheet1!$C$1)' ) do: [ :each |
			self
				assert: each
				names: ''
				dependsOn: #( 'A3' 'C1' 'C2' 'C3' )
				notOn: #( 'A4' 'C4' 'D1' ) ].
	self
		assert: 'SUMIF(A1:B2,1,C5)'
		names: ''
		dependsOn: #( 'B2' 'C5' 'D6' )
		notOn: #( 'E5' 'C7' ).
	self
		assert: 'SUMIF(A:A,1,C5)'
		names: ''
		dependsOn: #( 'A9' 'C5' 'C900' )
		notOn: #( 'C4' 'D5' ).
	self
		assert: 'SUMIF(A1:A3,1,C1:C5)'
		names: ''
		dependsOn: #( 'C5' )
		notOn: #( 'C6' ).
	self
		assert: 'SUMIF(A1:A3,1)'
		names: ''
		dependsOn: #( 'A3' )
		notOn: #( 'C1' ).
	self
		assert: 'SUMIF(A1:A3,1,)'
		names: ''
		dependsOn: #( 'A3' )
		notOn: #( 'C1' )
]

{ #category : 'tests' }
XLSXResultTest >> testExtendsTheCellsThatSUMIFFindsInAnotherWay [
	"The place of the first cell is not known then, so more results are removed than Excel needs."

	self
		assert: 'SUMIF(Tested,1,Added)'
		names: '<definedName name="Tested">Sheet1!$A$1:$A$3</definedName><definedName name="Added">Sheet1!$C$1</definedName>'
		dependsOn: #( 'A3' 'C1' 'C3' )
		notOn: #( 'A4' 'C4' ).
	self
		assert: 'SUMIF(A1:A3,1,INDEX(C1:C5,B1))'
		names: ''
		dependsOn: #( 'B1' 'C1' 'C5' 'C7' )
		notOn: #( 'C8' ).
	self
		assert: 'SUMIF(IF(B1,A1:A3,D1:D9),1,C1)'
		names: ''
		dependsOn: #( 'C9' )
		notOn: #( 'C10' ).
	self
		assert: '_xlfn.LET(_xlpm.x,A1:A3,SUMIF(_xlpm.x,1,C1))'
		names: ''
		dependsOn: #( 'A3' 'C3' )
		notOn: #(  ).
	self
		assert: '_xlfn.LET(_xlpm.x,C1,SUMIF(A1:A3,1,_xlpm.x))'
		names: ''
		dependsOn: #( 'A3' 'C3' )
		notOn: #(  ).
	self
		assert: 'SUMIF([1]Data!A1:A3,1,[1]Data!C1)'
		names: ''
		dependsOn: #(  )
		notOn: #( 'A3' 'C1' 'C3' )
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
XLSXResultTest >> testFollowsALongChainOfFormulas [
	"Each formula reads all the results above it, or the same very wide area. The time must not grow with the square of the formulas."

	#( 'SUM($A$1,H$1:H1)' 'SUM($A$1,AA:ZZ)' ) do: [ :each |
			| sheet |
			sheet := self sheetWithShared: each inRows: 20000.
			sheet at: 'B1' put: 3.
			self assert: (sheet at: 'H20000') equals: 1.
			sheet at: 'A1' put: 3.
			self assert: (sheet at: 'H1') isNil.
			self assert: (sheet at: 'H20000') isNil ]
]

{ #category : 'tests' }
XLSXResultTest >> testFollowsALongFormulaOfManyCells [
	"The time must not grow with the square of the references."

	| sheet |
	sheet := self sheetWithShared: ('+' join: ((1 to: 1500) collect: [ :each | 'B' , each asString ])) inRows: 400.
	sheet at: 'A1' put: 3.
	self assert: (sheet at: 'H1') equals: 1.
	sheet at: 'B1501' put: 3.
	self assert: (sheet at: 'H1') equals: 1.
	self assert: (sheet at: 'H2') isNil.
	self assert: (sheet at: 'H400') isNil
]

{ #category : 'tests' }
XLSXResultTest >> testFollowsEachNameOnce [
	"Each name uses the next one twice. To follow it each time would take years."

	self
		assert: 'nm_1'
		names: (self namesThatUse: '{1}+{1}' last: 'Sheet1!$A$1')
		dependsOn: #( 'A1' )
		notOn: #( 'B1' ).
	self
		assert: 'nm_1'
		names: (self namesThatUse: '{1}+{1}' last: 'Sheet1!XFD1')
		dependsOn: #( 'G20' )
		notOn: #( 'A1' ).
	self
		assert: 'nm_1'
		names: (self namesThatUse: '{1}+{1}' last: 'nm_1')
		dependsOn: #( 'A1' 'B1' )
		notOn: #(  )
]

{ #category : 'tests' }
XLSXResultTest >> testFollowsManySharedFormulasWithOneNumber [

	| sheet |
	sheet := self sheetWithRows: (String streamContents: [ :stream |
				          1 to: 20000 do: [ :row |
						          stream
						          <<
							          ('<row r="{1}"><c r="G{1}"><f t="shared" si="0" ref="G{1}:H{1}">A{1}</f><v>1</v></c><c r="H{1}"><f t="shared" si="0"/><v>1</v></c></row>'
								           format: { row }) ] ]).
	self assert: (sheet cellAt: 'H20000') formula equals: 'B20000'.
	sheet at: 'B20000' put: 3.
	self assert: (sheet rowAt: 20000) values equals: #( nil 3 nil nil nil nil 1 nil ).
	self assert: (sheet at: 'H19999') equals: 1
]

{ #category : 'tests' }
XLSXResultTest >> testFollowsNamesFromTheCellThatUsesThem [
	"The file writes a name for the cell A1. The place before the first column is the last column."

	self
		assert: 'left*2'
		names: '<definedName name="left">Sheet1!XFD1</definedName>'
		dependsOn: #( 'G20' )
		notOn: #( 'XFD1' 'G1' 'H19' ).
	self
		assert: 'above*2'
		names: '<definedName name="above">Sheet1!A1048576</definedName>'
		dependsOn: #( 'H19' )
		notOn: #( 'A1048576' 'G20' ).
	self
		assert: 'mixed'
		names: '<definedName name="mixed">Sheet1!$B1</definedName>'
		dependsOn: #( 'B20' )
		notOn: #( 'B1' 'I20' ).
	self
		assert: 'fixed'
		names: '<definedName name="fixed">Sheet1!$B$1</definedName>'
		dependsOn: #( 'B1' )
		notOn: #( 'B20' ).
	self
		assert: 'outer'
		names: '<definedName name="outer">SUM(left)</definedName><definedName name="left">Sheet1!XFD1</definedName>'
		dependsOn: #( 'G20' )
		notOn: #( 'XFD1' )
]

{ #category : 'tests' }
XLSXResultTest >> testFollowsNamesThatAreFunctions [

	self
		assert: 'AddRate(A1)'
		names: '<definedName name="AddRate">_xlfn.LAMBDA(_xlpm.x,_xlpm.x+Sheet1!$C$1)</definedName>'
		dependsOn: #( 'A1' 'C1' )
		notOn: #( 'A2' )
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
XLSXResultTest >> testFollowsRelativeNamesWhenRowsMove [
	"The name means the cell three rows below. The formula of A5 reads A8. After the row 6 is lost, this is the old A9."

	| sheet |
	sheet := (XLSXBookFixture new
		          rows:
			          '<row r="5"><c r="A5"><f>down</f><v>5</v></c><c r="B5"><f>place</f><v>5</v></c><c r="C5"><f>A8</f><v>5</v></c></row><row r="6"/><row r="8"><c r="A8"><v>5</v></c></row>';
		          epilogue:
			          '<definedNames><definedName name="down">Sheet1!A4</definedName><definedName name="place">ROW()</definedName></definedNames>';
		          workbook) sheets first.
	sheet removeRow: 6.
	self assert: (sheet rowAt: 5) values equals: #( nil nil 5 )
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
XLSXResultTest >> testGivesUpAfterTooManyWords [
	"Each SUMIF follows the names of its arguments again. After some time any cell may be one of those that the formula reads."

	| names formula |
	names := self namesThatUse: '{1}+{1}' last: 'Sheet1!$A$1'.
	self
		assert: 'SUMIF(nm_1,1,nm_1)'
		names: names
		dependsOn: #( 'A1' )
		notOn: #( 'B1' ).
	formula := '+' join: ((1 to: 100) collect: [ :each | 'SUMIF(nm_1,1,nm_1)' ]).
	self
		assert: formula
		names: names
		dependsOn: #( 'A1' 'B1' )
		notOn: #(  )
]

{ #category : 'tests' }
XLSXResultTest >> testGivesUpAfterTooManyWordsInOneWorkbook [
	"The first formulas are followed. The others may read any cell, and may use NOW."

	| sheet dependents |
	sheet := self sheetWithShared: 'A1+B1' inRows: 100.
	dependents := (XLSXDependencies on: sheet workbook maximumNumberOfWords: 50)
		              dependentsOf: { (sheet -> (XLSXArea from: 'Z1')) }
		              placesMoved: false
		              toggledRows: #(  ).
	self assert: (dependents collect: [ :each | each reference row ] as: Array) equals: (12 to: 100) asArray.
	dependents := (XLSXDependencies on: sheet workbook maximumNumberOfWords: 50) volatileDependents.
	self assert: (dependents collect: [ :each | each reference row ] as: Array) equals: (12 to: 100) asArray
]

{ #category : 'tests' }
XLSXResultTest >> testGivesUpWhenASUMIFIsInAnother [

	| nested |
	self
		assert: 'nm_1'
		names: (self namesThatUse: 'SUMIF({1},1,{1})' last: 'Sheet1!$A$1')
		dependsOn: #( 'A1' 'B1' )
		notOn: #(  ).
	nested := (1 to: 60) inject: 'A1' into: [ :formula :each | 'SUMIF({1},1,B1)' format: { formula } ].
	self
		assert: nested
		names: ''
		dependsOn: #( 'A1' 'B1' 'C1' )
		notOn: #(  ).
	self
		assert: 'SUMIF(A1:A3,SUMIF(B1:B3,1,C1),D1)'
		names: ''
		dependsOn: #( 'A3' 'B3' 'C3' 'D3' )
		notOn: #( 'C4' 'D4' 'E1' )
]

{ #category : 'tests' }
XLSXResultTest >> testRelativeNameInAnArrayFormula [
	"Each cell of the array may read another one, so any edit removes the results."

	| sheet |
	sheet := (XLSXBookFixture new
		          rows:
			          '<row r="1"><c r="B1"><f t="array" ref="B1:B2">left</f><v>1</v></c></row><row r="2"><c r="B2"><v>1</v></c></row>';
		          epilogue: '<definedNames><definedName name="left">Sheet1!XFD1</definedName></definedNames>';
		          workbook) sheets first.
	sheet at: 'A2' put: 3.
	self assert: (sheet at: 'B1') isNil.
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
XLSXResultTest >> testRemovesTheResultsInsideAnArray [
	"The file is wrong: another formula is in the area of the array. It loses its result with the array, and so does what reads it."

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="A1"><f t="array" ref="A1:A3">$D$1:$D$3</f><v>1</v></c><c r="D1"><v>1</v></c></row><row r="2"><c r="A2"><f t="array" ref="A2:B2">{5,6}</f><v>5</v></c><c r="B2"><v>6</v></c><c r="C2"><f>B2+1</f><v>7</v></c></row><row r="3"><c r="A3"><v>0</v></c><c r="C3"><f>1+1</f><v>2</v></c></row>'.
	sheet at: 'D1' put: 4.
	#( 'A1' 'A2' 'A3' 'B2' 'C2' ) do: [ :each | self assert: (sheet at: each) isNil ].
	self assert: (sheet at: 'C3') equals: 2
]

{ #category : 'tests' }
XLSXResultTest >> testRemovesTheResultsOfArraysThatCrossEachOther [
	"No program writes such a file. The areas are looked at once. The arrays share their last cell, so they lose their results together, and the cells outside of them keep their values."

	#( 'A6000' 'A3001' 'B1' ) do: [ :address |
			| sheet |
			sheet := self sheetWithCrossingArrays: 6000.
			sheet at: 'C6002' put: 5.
			self assert: (sheet at: 'C1') equals: 2.
			sheet at: address put: 3.
			1 to: 6001 do: [ :each | self assert: (sheet at: 3 @ each) isNil ].
			self assert: (sheet at: 'C6002') equals: 5.
			self assert: (sheet at: 'D7') equals: 7 ]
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
