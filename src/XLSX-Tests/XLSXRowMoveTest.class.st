"
I test the rows added to a sheet and removed from it, and what must follow them.
"
Class {
	#name : 'XLSXRowMoveTest',
	#superclass : 'XLSXTestCase',
	#category : 'XLSX-Tests-Tests',
	#package : 'XLSX-Tests',
	#tag : 'Tests'
}

{ #category : 'support' }
XLSXRowMoveTest >> anchor: attributes from: aRow offset: anOffset to: anotherRow offset: anotherOffset [
	"The rows of an anchor count from 0."

	^ '<d:twoCellAnchor{1}><d:from><d:col>1</d:col><d:colOff>0</d:colOff><d:row>{2}</d:row><d:rowOff>{3}</d:rowOff></d:from><d:to><d:col>4</d:col><d:colOff>0</d:colOff><d:row>{4}</d:row><d:rowOff>{5}</d:rowOff></d:to></d:twoCellAnchor>'
		  format: {
				  attributes.
				  aRow.
				  anOffset.
				  anotherRow.
				  anotherOffset }
]

{ #category : 'support' }
XLSXRowMoveTest >> assertAnchor: aString after: aBlock is: anotherString [

	| book |
	book := self workbookWithDrawing: aString chart: 'Data!$A$1'.
	aBlock value: book sheets first.
	self assert: ((self textOf: 'xl/drawings/drawing1.xml' in: book) copyAfter: $>) equals: anotherString , '</d:wsDr>'
]

{ #category : 'support' }
XLSXRowMoveTest >> assertRefused: aBlock in: aWorkbook because: aString [
	"A refused change changes nothing."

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
XLSXRowMoveTest >> formulasOf: aSheet [
	"The addresses of the cells with their formulas, in a string."

	^ ' ' join: (Array streamContents: [ :stream |
				   aSheet formulaCellsDo: [ :each |
						   stream nextPut: ('{1}={2}' format: {
									    each reference.
									    each formula }) ] ])
]

{ #category : 'support' }
XLSXRowMoveTest >> rowsWithTwoGroups [
	"Two groups of cells share the formula 0. A1:A2 reads the column B, and A5:A6 the column C."

	^ '<row r="1"><c r="A1"><f t="shared" ref="A1:A2" si="0">B1</f><v>1</v></c></row><row r="2"><c r="A2"><f t="shared" si="0"/><v>1</v></c></row><row r="5"><c r="A5"><f t="shared" ref="A5:A6" si="0">C5*2</f><v>1</v></c></row><row r="6"><c r="A6"><f t="shared" si="0"/><v>1</v></c></row>'
]

{ #category : 'tests' }
XLSXRowMoveTest >> testAddRow [

	| sheet |
	sheet := self sheetWithRows: '<row r="2"><c r="A2"><v>1</v></c></row><row r="9" ht="20"/>'.
	self assert: (sheet addRow: #( 'x' nil 3 )) number equals: 3.
	sheet := (self reread: sheet workbook) sheets first.
	self assert: (sheet at: 'A3') equals: 'x'.
	self assert: (sheet at: 'B3') equals: nil.
	self assert: (sheet at: 'C3') equals: 3
]

{ #category : 'tests' }
XLSXRowMoveTest >> testArrayFormula [

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="2"><c r="B2"><f t="array" ref="B2:B3">A2:A3*2</f><v>2</v></c></row><row r="3"><c r="B3"><v>4</v></c></row>'.
	self assertRefused: [ sheet insertRows: 1 before: 3 ] in: sheet workbook because: 'array formula'.
	self assertRefused: [ sheet removeRow: 3 ] in: sheet workbook because: 'array formula'.
	sheet insertRows: 1 before: 1.
	self assert:
		((self rowsOf: (self reread: sheet workbook) sheets first) includesSubstring: '<f t="array" ref="B3:B4">A3:A4*2</f>')
]

{ #category : 'tests' }
XLSXRowMoveTest >> testChartsFollow [

	| book |
	book := self workbookWithDrawing: '' chart: '(Data!$A$3:$A$9,Data!$C$3)'.
	self assertRefused: [ book sheets first removeRow: 3 ] in: book because: 'chart'.
	book sheets first insertRows: 1 before: 5.
	self assert: ((self textOf: 'xl/charts/chart1.xml' in: book) includesSubstring: '<c:f>(Data!$A$3:$A$10,Data!$C$3)</c:f>')
]

{ #category : 'tests' }
XLSXRowMoveTest >> testCommentsGoWithTheirCells [

	| book |
	book := XLSXBookFixture new
		        sheet: 'Data' with: '<sheetData/><legacyDrawing r:id="rId2"/>';
		        relationshipsOfSheet: 1 are: {
				        ('comments' -> '../comments1.xml').
				        ('vmlDrawing' -> '../drawings/old.xml') };
		        part: 'xl/comments1.xml'
		        type: 'openxmlformats-officedocument.spreadsheetml.comments+xml'
		        contents:
			        '<comments xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><authors><author/></authors><commentList><comment ref="A2" authorId="0"><text><t>gone</t></text></comment><comment ref="A5" authorId="0"><text><t>kept</t></text></comment></commentList></comments>';
		        part: 'xl/drawings/old.xml'
		        type: 'openxmlformats-officedocument.vmlDrawing'
		        contents: (String streamContents: [ :stream |
						         stream << '<xml xmlns:v="urn:schemas-microsoft-com:vml" xmlns:x="urn:schemas-microsoft-com:office:excel">'.
						         #( 1 4 ) do: [ :each |
									         stream
									         <<
										         ('<v:shape id="s{1}"><x:ClientData ObjectType="Note"><x:Anchor>1, 15, {1}, 2, 3, 15, {2}, 4</x:Anchor><x:Row>{1}</x:Row><x:Column>0</x:Column></x:ClientData></v:shape>'
											          format: {
													          each.
													          (each + 3) }) ].
						         stream << '</xml>' ]);
		        workbook.
	book sheets first removeRow: 2.
	self deny: ((self textOf: 'xl/comments1.xml' in: book) includesSubstring: 'gone').
	self assert: ((self textOf: 'xl/comments1.xml' in: book) includesSubstring: '<comment ref="A4"').
	self
		assert: (self textOf: 'xl/drawings/old.xml' in: book)
		equals:
		'<xml xmlns:v="urn:schemas-microsoft-com:vml" xmlns:x="urn:schemas-microsoft-com:office:excel"><v:shape id="s4"><x:ClientData ObjectType="Note"><x:Anchor>1, 15, 3, 2, 3, 15, 6, 4</x:Anchor><x:Row>3</x:Row><x:Column>0</x:Column></x:ClientData></v:shape></xml>'
]

{ #category : 'tests' }
XLSXRowMoveTest >> testDrawingWithoutItsRowsKeepsItsSize [

	self
		assertAnchor: (self
				 anchor: ''
				 from: 4
				 offset: 10
				 to: 9
				 offset: 20)
		after: [ :sheet | sheet removeRowsFrom: 3 to: 20 ]
		is: (self
				 anchor: ''
				 from: 2
				 offset: 0
				 to: 7
				 offset: 20)
]

{ #category : 'tests' }
XLSXRowMoveTest >> testDrawingsFollow [

	self
		assertAnchor: (self
				 anchor: ''
				 from: 4
				 offset: 10
				 to: 9
				 offset: 20)
		after: [ :sheet | sheet insertRows: 2 before: 1 ]
		is: (self
				 anchor: ''
				 from: 6
				 offset: 10
				 to: 11
				 offset: 20).
	self
		assertAnchor: (self
				 anchor: ''
				 from: 4
				 offset: 10
				 to: 9
				 offset: 20)
		after: [ :sheet | sheet insertRows: 2 before: 7 ]
		is: (self
				 anchor: ''
				 from: 4
				 offset: 10
				 to: 11
				 offset: 20).
	self
		assertAnchor: (self
				 anchor: ' editAs="oneCell"'
				 from: 4
				 offset: 10
				 to: 9
				 offset: 20)
		after: [ :sheet | sheet insertRows: 2 before: 7 ]
		is: (self
				 anchor: ' editAs="oneCell"'
				 from: 4
				 offset: 10
				 to: 9
				 offset: 20).
	self
		assertAnchor: (self
				 anchor: ' editAs="absolute"'
				 from: 4
				 offset: 10
				 to: 9
				 offset: 20)
		after: [ :sheet | sheet insertRows: 2 before: 1 ]
		is: (self
				 anchor: ' editAs="absolute"'
				 from: 4
				 offset: 10
				 to: 9
				 offset: 20)
]

{ #category : 'tests' }
XLSXRowMoveTest >> testFilterKeepsItsHeaders [

	| book |
	book := self workbookWith: '<sheetData/><autoFilter ref="A2:B9"/>'.
	self assertRefused: [ book sheets first removeRow: 2 ] in: book because: 'headers of the filter'.
	book sheets first removeRowsFrom: 4 to: 5.
	self assert: ((self sourceOf: (self reread: book) sheets first) includesSubstring: '<autoFilter ref="A2:B7"/>')
]

{ #category : 'tests' }
XLSXRowMoveTest >> testFormulaThatLosesItsCellIsRefused [

	| sheet |
	sheet := self sheetWithRows: '<row r="1"><c r="B1"><f>A2+1</f></c></row><row r="2"><c r="A2"><v>1</v></c></row>'.
	self
		assertRefused: [ sheet removeRow: 2 ]
		in: sheet workbook
		because: 'The row 2 of the sheet ''Sheet1'' was not removed: the formula ''A2+1'''
]

{ #category : 'tests' }
XLSXRowMoveTest >> testFormulasFollowInsertedRows [

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="B1"><f>A1+A3+$A$3</f></c><c r="C1"><f>SUM(A1:A3)</f></c><c r="D1"><f>SUM(A:A)+SUM(3:4)</f></c></row><row r="3"><c r="B3"><f>A3&amp;"A3"</f></c></row>'.
	sheet insertRows: 1 before: 2.
	self
		assert: (self formulasOf: (self reread: sheet workbook) sheets first)
		equals: 'B1=A1+A4+$A$4 C1=SUM(A1:A4) D1=SUM(A:A)+SUM(4:5) B4=A4&"A3"'
]

{ #category : 'tests' }
XLSXRowMoveTest >> testFormulasFollowRemovedRows [

	| sheet |
	sheet := self sheetWithRows: '<row r="1"><c r="B1"><f>SUM(A2:A5)+A6</f></c></row><row r="3"><c r="A3"><v>1</v></c></row>'.
	sheet removeRowsFrom: 2 to: 3.
	self assert: (self formulasOf: (self reread: sheet workbook) sheets first) equals: 'B1=SUM(A2:A3)+A4'
]

{ #category : 'tests' }
XLSXRowMoveTest >> testFormulasOfOtherSheetsFollow [

	| book |
	book := XLSXBookFixture new
		        rows: '<row r="5"><c r="A5"><v>1</v></c></row>';
		        rows: '<row r="5"><c r="A5"><f>Sheet1!A5+A5</f></c></row>';
		        workbook.
	book sheets first insertRows: 2 before: 1.
	self assert: (self formulasOf: (self reread: book) sheets second) equals: 'A5=Sheet1!A7+A5'
]

{ #category : 'tests' }
XLSXRowMoveTest >> testInsertRows [

	| sheet |
	sheet := self sheetWithRows: '<row r="1"><c r="A1"><v>1</v></c></row><row r="3" ht="20"><c r="A3"><v>3</v></c></row>'.
	sheet insertRows: 2 before: 2.
	self assert: (sheet at: 'A5') equals: 3.
	self assert: (sheet at: 'A3') equals: nil.
	self
		assert: (self rowsOf: (self reread: sheet workbook) sheets first)
		equals: '<row r="1"><c r="A1"><v>1</v></c></row><row r="5" ht="20"><c r="A5"><v>3</v></c></row>'
]

{ #category : 'tests' }
XLSXRowMoveTest >> testLinksAndBreaksFollow [

	| book source |
	book := self workbookWith:
		        '<sheetData/><hyperlinks><hyperlink ref="A5" location="Data!A1"/></hyperlinks><rowBreaks count="1" manualBreakCount="1"><brk id="4" max="16383" man="1"/></rowBreaks>'.
	book sheets first insertRows: 3 before: 2.
	source := self sourceOf: (self reread: book) sheets first.
	self assert: (source includesSubstring: '<hyperlink ref="A8" location="Data!A1"/>').
	self assert: (source includesSubstring: '<brk id="7"')
]

{ #category : 'tests' }
XLSXRowMoveTest >> testMergedAreas [

	| book source |
	book := self workbookWith:
		        '<sheetData/><mergeCells count="3"><mergeCell ref="A1:B1"/><mergeCell ref="A2:A3"/><mergeCell ref="A5:B6"/></mergeCells>'.
	book sheets first removeRow: 3.
	source := self sourceOf: (self reread: book) sheets first.
	self assert: (source includesSubstring: '<mergeCells count="2"><mergeCell ref="A1:B1"/><mergeCell ref="A4:B5"/></mergeCells>').
	book sheets first removeRowsFrom: 1 to: 9.
	self deny: ((self sourceOf: (self reread: book) sheets first) includesSubstring: 'mergeCell')
]

{ #category : 'tests' }
XLSXRowMoveTest >> testNameThatDependsOnItsPlaceIsRefused [

	| book |
	book := XLSXBookFixture new
		        rows: '<row r="5"><c r="A5"><v>1</v></c></row>';
		        epilogue: '<definedNames><definedName name="near">Sheet1!$A5</definedName></definedNames>';
		        workbook.
	self assertRefused: [ book sheets first insertRows: 1 before: 2 ] in: book because: 'dollar sign'
]

{ #category : 'tests' }
XLSXRowMoveTest >> testNamesFollow [

	| book |
	book := XLSXBookFixture new
		        rows: '<row r="5"><c r="A5"><v>1</v></c></row>';
		        epilogue:
			        '<definedNames><definedName name="_xlnm.Print_Titles" localSheetId="0">Sheet1!$5:$6</definedName><definedName name="total">Sheet1!$A$5</definedName></definedNames>';
		        workbook.
	self assertRefused: [ book sheets first removeRow: 5 ] in: book because: 'total'.
	book sheets first insertRows: 1 before: 2.
	self assert: ((self reread: book) names collect: [ :each | each formula ] as: Array) equals: #( 'Sheet1!$6:$7' 'Sheet1!$A$6' )
]

{ #category : 'tests' }
XLSXRowMoveTest >> testRemoveRows [

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="A1"><v>1</v></c></row><row r="2"><c r="A2"><v>2</v></c></row><row r="3"><c r="A3"><v>3</v></c></row>'.
	sheet removeRow: 2.
	self
		assert: (self rowsOf: (self reread: sheet workbook) sheets first)
		equals: '<row r="1"><c r="A1"><v>1</v></c></row><row r="2"><c r="A2"><v>3</v></c></row>'.
	sheet removeRowsFrom: 1 to: 5.
	self assertEmpty: (self reread: sheet workbook) sheets first rows
]

{ #category : 'tests' }
XLSXRowMoveTest >> testResultsThatMayBeWrongAreRemoved [
	"Only the sum covers the new row."

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="B1"><f>SUM(A1:A3)</f><v>1</v></c><c r="C1"><f>A3+1</f><v>2</v></c><c r="D1"><f>ROW(A3)</f><v>3</v></c></row><row r="3"><c r="A3"><v>1</v></c></row>'.
	sheet insertRows: 1 before: 2.
	sheet := (self reread: sheet workbook) sheets first.
	self assert: (sheet cellAt: 'B1') value equals: nil.
	self assert: (sheet cellAt: 'C1') value equals: 2.
	self assert: (sheet cellAt: 'D1') value equals: nil
]

{ #category : 'tests' }
XLSXRowMoveTest >> testRowNumbersOutOfTheSheet [

	| sheet |
	sheet := self sheetWithRows: '<row r="1048576"><c r="A1048576"><v>1</v></c></row>'.
	self should: [ sheet insertRows: 1 before: 0 ] raise: XLSXError.
	self should: [ sheet removeRow: 1048577 ] raise: XLSXError.
	self assertRefused: [ sheet insertRows: 1 before: 5 ] in: sheet workbook because: 'its last row, 1048576, would leave the sheet'
]

{ #category : 'tests' }
XLSXRowMoveTest >> testRowsWithoutNumbers [
	"A row and a cell may leave out their address, which is then the next one."

	| sheet |
	sheet := self sheetWithRows: '<row><c><v>1</v></c></row><row><c><v>2</v></c><c><v>3</v></c></row>'.
	sheet insertRows: 1 before: 2.
	sheet := (self reread: sheet workbook) sheets first.
	self assert: (sheet at: 'A3') equals: 2.
	self assert: (sheet at: 'B3') equals: 3
]

{ #category : 'tests' }
XLSXRowMoveTest >> testRuleWithoutOneTextIsRefused [
	"After the change the rows above need A9 and those below A10, relative to one first cell."

	| book |
	book := self workbookWith:
		        '<sheetData/><conditionalFormatting sqref="B1:B9"><cfRule type="expression" priority="1"><formula>A4=1</formula></cfRule></conditionalFormatting>'.
	self assertRefused: [ book sheets first insertRows: 1 before: 6 ] in: book because: 'conditional format'
]

{ #category : 'tests' }
XLSXRowMoveTest >> testRulesFollow [
	"The formula of a rule is written for the first cell of its areas."

	| book source |
	book := self workbookWith:
		        '<sheetData/><conditionalFormatting sqref="A2:A9"><cfRule type="expression" priority="1"><formula>B2&gt;$C$1</formula></cfRule></conditionalFormatting><dataValidations count="1"><dataValidation type="list" sqref="D4"><formula1>$E$4:$E$8</formula1></dataValidation></dataValidations>'.
	book sheets first insertRows: 2 before: 1.
	source := self sourceOf: (self reread: book) sheets first.
	self assert: (source includesSubstring: 'sqref="A4:A11"').
	self assert: (source includesSubstring: '<formula>B4&gt;$C$3</formula>').
	self assert: (source includesSubstring: 'sqref="D6"><formula1>$E$6:$E$10</formula1>').
	book sheets first removeRow: 6.
	self deny: ((self sourceOf: (self reread: book) sheets first) includesSubstring: 'dataValidation')
]

{ #category : 'tests' }
XLSXRowMoveTest >> testSharedFormulaAcrossTheRows [
	"The cells of a shared formula have one text, which is right for all of them only when they move together."

	| rows sheet |
	rows := '<row r="1"><c r="B1"><f t="shared" ref="B1:B3" si="0">A1*2</f></c></row><row r="2"><c r="B2"><f t="shared" si="0"/></c></row><row r="3"><c r="B3"><f t="shared" si="0"/></c></row>'.
	{
		(1 -> 'B2=A2*2 B3=A3*2 B4=A4*2').
		(2 -> 'B1=A1*2 B3=A3*2 B4=A4*2').
		(9 -> 'B1=A1*2 B2=A2*2 B3=A3*2') } do: [ :each |
			sheet := self sheetWithRows: rows.
			sheet insertRows: 1 before: each key.
			self assert: (self formulasOf: (self reread: sheet workbook) sheets first) equals: each value ].
	sheet := self sheetWithRows: rows.
	sheet removeRow: 1.
	self assert: (self formulasOf: (self reread: sheet workbook) sheets first) equals: 'B1=A1*2 B2=A2*2'
]

{ #category : 'tests' }
XLSXRowMoveTest >> testTheOtherPartsKeepTheirBytes [

	| book original |
	book := XLSXBookFixture new
		        rows: '<row r="1"><c r="A1"><v>1</v></c></row>';
		        rows: '<row r="1"><c r="A1"><f>1+1</f><v>2</v></c></row>';
		        styles: '<fonts/>';
		        workbook.
	original := book package.
	book sheets first insertRows: 1 before: 1.
	self deny: book sheets second part isChanged.
	self deny: (original partNamed: 'xl/styles.xml') isChanged
]

{ #category : 'tests' }
XLSXRowMoveTest >> testTwoGroupsWithTheSameNumber [

	| sheet |
	sheet := self sheetWithRows: self rowsWithTwoGroups.
	self assert: (sheet formulaAt: 'A2') equals: 'B2'.
	self assert: (sheet formulaAt: 'A6') equals: 'C6*2'.
	sheet insertRows: 1 before: 1.
	self assert: (self formulasOf: (self rereadSheet: sheet)) equals: 'A2=B2 A3=B3 A6=C6*2 A7=C7*2'
]

{ #category : 'tests' }
XLSXRowMoveTest >> testTwoGroupsWithTheSameNumberLoseTheirFirstCell [

	{
		('A1' -> 'A2=B2 A5=C5*2 A6=C6*2').
		('A5' -> 'A1=B1 A2=B2 A6=C6*2') } do: [ :each |
			| sheet |
			sheet := self sheetWithRows: self rowsWithTwoGroups.
			sheet at: each key put: 3.
			self assert: (self formulasOf: sheet) equals: each value.
			self assert: (self formulasOf: (self rereadSheet: sheet)) equals: each value ]
]

{ #category : 'tests' }
XLSXRowMoveTest >> testTwoGroupsWithTheSameNumberSideBySide [

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="A1"><f t="shared" ref="A1:A2" si="0">B1</f></c><c r="D1"><f t="shared" ref="D1:D2" si="0">E1*2</f></c></row><row r="2"><c r="A2"><f t="shared" si="0"/></c><c r="D2"><f t="shared" si="0"/></c></row>'.
	self assert: (sheet formulaAt: 'A2') equals: 'B2'.
	self assert: (sheet formulaAt: 'D2') equals: 'E2*2'.
	sheet removeRow: 1.
	self assert: (self formulasOf: (self rereadSheet: sheet)) equals: 'A1=B1 D1=E1*2'
]

{ #category : 'tests' }
XLSXRowMoveTest >> testUnknownElementIsRefused [
	"An element with an area that the library does not know would point to other cells."

	| book |
	book := self workbookWith: '<sheetData/><futureThing ref="A2:B9"/>'.
	self assertRefused: [ book sheets first insertRows: 1 before: 1 ] in: book because: 'futureThing'
]

{ #category : 'support' }
XLSXRowMoveTest >> textOf: aName in: aWorkbook [
	"What the part holds after the workbook was written."

	^ (((self reread: aWorkbook) package partNamed: aName) ifNil: [ ^ nil ]) contents utf8Decoded
]

{ #category : 'support' }
XLSXRowMoveTest >> workbookWith: aString [
	"A workbook with one sheet that holds this."

	^ XLSXBookFixture new
		  sheet: 'Data' with: aString;
		  workbook
]

{ #category : 'support' }
XLSXRowMoveTest >> workbookWithDrawing: anAnchor chart: aFormula [

	^ XLSXBookFixture new
		  sheet: 'Data' with: '<sheetData/><drawing r:id="rId1"/>';
		  relationshipsOfSheet: 1 are: { ('drawing' -> '../drawings/drawing1.xml') };
		  part: 'xl/drawings/drawing1.xml'
		  type: 'openxmlformats-officedocument.drawing+xml'
		  contents:
			  ('<d:wsDr xmlns:d="http://schemas.openxmlformats.org/drawingml/2006/spreadsheetDrawing">{1}</d:wsDr>' format: { anAnchor });
		  part: 'xl/drawings/_rels/drawing1.xml.rels'
		  contents: (XLSXBookFixture new relationships: { ('chart' -> '../charts/chart1.xml') });
		  part: 'xl/charts/chart1.xml'
		  type: 'openxmlformats-officedocument.drawingml.chart+xml'
		  contents:
			  ('<c:chartSpace xmlns:c="http://schemas.openxmlformats.org/drawingml/2006/chart"><c:f>{1}</c:f></c:chartSpace>' format:
					   { aFormula });
		  workbook
]
