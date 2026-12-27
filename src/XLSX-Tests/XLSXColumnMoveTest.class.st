"
I test the columns added to a sheet and removed from it, and all that has to follow them.
"
Class {
	#name : 'XLSXColumnMoveTest',
	#superclass : 'XLSXTestCase',
	#category : 'XLSX-Tests-Tests',
	#package : 'XLSX-Tests',
	#tag : 'Tests'
}

{ #category : 'support' }
XLSXColumnMoveTest >> formulasAfter: aBlock in: rows [
	"The formulas of the sheet when it is read again after the edit."

	| sheet |
	sheet := self sheetWithRows: rows.
	aBlock value: sheet.
	^ self formulasOf: (self rereadSheet: sheet)
]

{ #category : 'support' }
XLSXColumnMoveTest >> frameAfter: aBlock in: aString [
	"What the sheet says besides its rows."

	| book |
	book := self workbookWith: aString.
	aBlock value: book sheets first.
	^ ((self sourceOf: (self reread: book) sheets first) copyAfter: $>) copyAfter: $>
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testArrayFormula [

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="A1"><v>1</v></c><c r="C1"><f t="array" ref="C1:D1">A1:B1*2</f><v>2</v></c><c r="D1"><v>4</v></c></row>'.
	self
		assertRefused: [ sheet insertColumns: 1 before: 'D' ]
		in: sheet workbook
		because: 'the columns cross the array formula of C1:D1'.
	self assertRefused: [ sheet removeColumn: 'C' ] in: sheet workbook because: 'array formula'.
	sheet insertColumns: 1 before: 'C'.
	self assert: ((self rowsOf: (self rereadSheet: sheet)) includesSubstring: '<c r="D1"><f t="array" ref="D1:E1">A1:B1*2</f>').
	sheet removeColumnsFrom: 'D' to: 'E'.
	self assert: (self formulasOf: (self rereadSheet: sheet)) equals: ''
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testArrayFormulaToTheEndOfTheSheet [
	"The area cannot lose a cell, and what goes to the end of the sheet would stay there."

	#( 'C1:XFD1' 'C1:C1048576' 'C1:XFD1048576' ) do: [ :each |
			| sheet |
			sheet := self sheetWithRows: ('<row r="1"><c r="C1"><f t="array" ref="{1}">$A$1*2</f><v>2</v></c></row>' format: { each }).
			each = 'C1:C1048576' ifFalse: [
					self
						assertRefused: [ sheet insertColumns: 1 before: 'B' ]
						in: sheet workbook
						because: ('the array formula of {1} goes to the end of the sheet' format: { each }).
					self assertRefused: [ sheet removeColumn: 'B' ] in: sheet workbook because: 'goes to the end of the sheet' ].
			each = 'C1:XFD1' ifFalse: [
				self assertRefused: [ sheet insertRows: 1 before: 1 ] in: sheet workbook because: 'goes to the end of the sheet' ] ]
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testArrayFormulaWithoutAnArea [
	"Without the area, the cells that the formula fills would be lost."

	#( ' ref="C1:XFE1048577"' ' ref=""' '' ) do: [ :each |
			| sheet reason |
			sheet := self sheetWithRows: ('<row r="1"><c r="C1"><f t="array"{1}>$A$1*2</f><v>2</v></c></row>' format: { each }).
			reason := 'the array formula of the cell C1 of the sheet ''Sheet1'' has no area that a sheet can have'.
			self assertRefused: [ sheet insertColumns: 1 before: 'A' ] in: sheet workbook because: reason.
			self assertRefused: [ sheet removeRow: 5 ] in: sheet workbook because: reason ]
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testChartsFollow [

	| book |
	book := self workbookWithDrawing: '' chart: '(Data!$B$1:$D$1,Data!$F$3)'.
	self assertRefused: [ book sheets first removeColumn: 'F' ] in: book because: 'chart'.
	book sheets first insertColumns: 1 before: 'D'.
	self assert: ((self textOf: 'xl/charts/chart1.xml' in: book) includesSubstring: '<c:f>(Data!$B$1:$E$1,Data!$G$3)</c:f>')
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testColumnsOutOfTheSheet [
	"The last column that a sheet has is XFD."

	| sheet |
	sheet := self sheetWithRows: '<row r="1"><c r="XFD1"><v>1</v></c></row>'.
	self should: [ sheet insertColumns: 1 before: 'XFE' ] raise: XLSXValueError.
	self should: [ sheet insertColumns: 0 before: 'A' ] raise: XLSXValueError.
	self should: [ sheet removeColumnsFrom: 'C' to: 'A' ] raise: XLSXValueError.
	self should: [ sheet removeColumn: 0 ] raise: XLSXValueError.
	{
		1.
		(10 raisedTo: 9) } do: [ :each |
		self assertRefused: [ sheet insertColumns: each before: 'A' ] in: sheet workbook because: 'the cell XFD1 would leave the sheet' ]
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testCommentsGoWithTheirCells [

	| book |
	book := XLSXBookFixture new
		        sheet: 'Data' with: '<sheetData/><legacyDrawing r:id="rId2"/>';
		        relationshipsOfSheet: 1 are: {
				        ('comments' -> '../comments1.xml').
				        ('vmlDrawing' -> '../drawings/old.xml') };
		        part: 'xl/comments1.xml'
		        type: 'openxmlformats-officedocument.spreadsheetml.comments+xml'
		        contents:
			        '<comments xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><authors><author/></authors><commentList><comment ref="B1" authorId="0"><text><t>gone</t></text></comment><comment ref="E1" authorId="0"><text><t>kept</t></text></comment></commentList></comments>';
		        part: 'xl/drawings/old.xml'
		        type: 'openxmlformats-officedocument.vmlDrawing'
		        contents: (String streamContents: [ :stream |
						         stream << '<xml xmlns:v="urn:schemas-microsoft-com:vml" xmlns:x="urn:schemas-microsoft-com:office:excel">'.
						         #( 1 4 ) do: [ :each |
									         stream
									         <<
										         ('<v:shape id="s{1}"><x:ClientData ObjectType="Note"><x:Anchor>{1}, 15, 0, 2, {2}, 15, 3, 4</x:Anchor><x:Row>0</x:Row><x:Column>{1}</x:Column></x:ClientData></v:shape>'
											          format: {
													          each.
													          (each + 2) }) ].
						         stream << '</xml>' ]);
		        workbook.
	book sheets first removeColumn: 'B'.
	self deny: ((self textOf: 'xl/comments1.xml' in: book) includesSubstring: 'gone').
	self assert: ((self textOf: 'xl/comments1.xml' in: book) includesSubstring: '<comment ref="D1"').
	self
		assert: (self textOf: 'xl/drawings/old.xml' in: book)
		equals:
		'<xml xmlns:v="urn:schemas-microsoft-com:vml" xmlns:x="urn:schemas-microsoft-com:office:excel"><v:shape id="s4"><x:ClientData ObjectType="Note"><x:Anchor>3, 15, 0, 2, 5, 15, 3, 4</x:Anchor><x:Row>0</x:Row><x:Column>3</x:Column></x:ClientData></v:shape></xml>'
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testDrawingThatLosesItsEnd [
	"The column of the end is removed. The drawing then ends where that column started, without its old offset."

	| book text |
	book := self
		        workbookWithDrawing: ((self
				          anchor: ''
				          from: 2
				          offset: 0
				          to: 5
				          offset: 0) copyReplaceAll: '<d:col>4</d:col><d:colOff>0' with: '<d:col>4</d:col><d:colOff>900')
		        chart: 'Data!$A$1'.
	book sheets first removeColumnsFrom: 'E' to: 'F'.
	text := self textOf: 'xl/drawings/drawing1.xml' in: book.
	self assert: (text includesSubstring: '<d:to><d:col>4</d:col><d:colOff>0</d:colOff>')
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testDrawingsFollow [
	"The drawing goes from the column B to the start of the column E."

	| book text |
	book := self
		        workbookWithDrawing: (self
				         anchor: ''
				         from: 2
				         offset: 0
				         to: 5
				         offset: 0)
		        chart: 'Data!$A$1'.
	book sheets first insertColumns: 2 before: 'C'.
	text := self textOf: 'xl/drawings/drawing1.xml' in: book.
	self assert: (text includesSubstring: '<d:from><d:col>1</d:col>').
	self assert: (text includesSubstring: '<d:to><d:col>6</d:col>').
	book sheets first insertColumns: 1 before: 'A'.
	text := self textOf: 'xl/drawings/drawing1.xml' in: book.
	self assert: (text includesSubstring: '<d:from><d:col>2</d:col>').
	self assert: (text includesSubstring: '<d:to><d:col>7</d:col>').
	self assert: (text includesSubstring: '<d:row>2</d:row>')
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testFilter [
	"The filter counts its columns from 0."

	| xml |
	xml := '<sheetData/><autoFilter ref="B1:E9"><filterColumn colId="0" hiddenButton="1"/><filterColumn colId="2"><filters><filter val="x"/></filters></filterColumn></autoFilter>'.
	self assert: ((self frameAfter: [ :sheet | sheet insertColumns: 1 before: 'C' ] in: xml) includesSubstring:
			 '<autoFilter ref="B1:F9"><filterColumn colId="0" hiddenButton="1"/><filterColumn colId="3">').
	self assert: ((self frameAfter: [ :sheet | sheet removeColumnsFrom: 'A' to: 'B' ] in: xml) includesSubstring:
			 '<autoFilter ref="A1:C9"><filterColumn colId="1">').
	(self workbookWith: xml) in: [ :book |
			self
				assertRefused: [ book sheets first removeColumn: 'D' ]
				in: book
				because: 'the filter at B1:E9 has a condition on the column D' ]
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testFormulaThatLosesItsCellIsRefused [

	| sheet |
	sheet := self sheetWithRows: '<row r="1"><c r="A1"><f>B1+1</f></c><c r="B1"><v>1</v></c></row>'.
	self
		assertRefused: [ sheet removeColumnsFrom: 'B' to: 'C' ]
		in: sheet workbook
		because: 'The columns B to C of the sheet ''Sheet1'' were not removed: the formula ''B1+1'''
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testFormulasFollowInsertedColumns [
	"Dollar signs say what copying does, and nothing about moving. The rows 3:4 and the text in quotes stay."

	self
		assert: (self
				 formulasAfter: [ :sheet | sheet insertColumns: 2 before: 'C' ]
				 in:
				 '<row r="1"><c r="A1"><f>B1+C1+$C1+C$1+$C$1</f></c><c r="B1"><f>SUM(A1:C1)+SUM(C1:D1)+SUM(A1:B1)</f></c><c r="D1"><f>SUM(C:C)+SUM(B:D)+SUM(3:4)&amp;"C1"</f></c></row>')
		equals: 'A1=B1+E1+$E1+E$1+$E$1 B1=SUM(A1:E1)+SUM(E1:F1)+SUM(A1:B1) F1=SUM(E:E)+SUM(B:F)+SUM(3:4)&"C1"'
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testFormulasFollowRemovedColumns [

	self
		assert: (self
				 formulasAfter: [ :sheet | sheet removeColumnsFrom: 'B' to: 'C' ]
				 in: '<row r="1"><c r="A1"><f>SUM(B1:D1)+E1+SUM(A:C)</f></c><c r="C1"><v>1</v></c><c r="E1"><f>A1+1</f></c></row>')
		equals: 'A1=SUM(B1:B1)+C1+SUM(A:A) C1=A1+1'
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testFormulasOfOtherSheetsFollow [

	| book |
	book := XLSXBookFixture new
		        rows: '<row r="1"><c r="C1"><v>1</v></c></row>';
		        rows: '<row r="1"><c r="C1"><f>Sheet1!C1+C1+[1]Sheet1!C1+SUM(Sheet1:Sheet2!A1)</f></c></row>';
		        workbook.
	book sheets first insertColumns: 1 before: 'B'.
	self assert: (self formulasOf: (self reread: book) sheets second) equals: 'C1=Sheet1!D1+C1+[1]Sheet1!C1+SUM(Sheet1:Sheet2!A1)'.
	self assertRefused: [ book sheets first insertColumns: 1 before: 'A' ] in: book because: 'Sheet1:Sheet2!A1'
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testFrozenColumns [

	| sheet |
	sheet := self newSheet.
	sheet freezeRows: 1 columns: 2.
	sheet insertColumns: 1 before: 'B'.
	sheet := self rereadSheet: sheet.
	self assert: sheet frozenColumns equals: 3.
	self assert: sheet frozenRows equals: 1.
	sheet insertColumns: 1 before: 'D'.
	self assert: sheet frozenColumns equals: 3.
	sheet removeColumnsFrom: 'A' to: 'C'.
	sheet := self rereadSheet: sheet.
	self assert: sheet frozenColumns equals: 0.
	self assert: sheet frozenRows equals: 1.
	sheet insertRows: 1 before: 1.
	self assert: (self rereadSheet: sheet) frozenRows equals: 2
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testInsertColumns [

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="1" spans="1:3"><c r="A1"><v>1</v></c><c r="C1" s="0"><v>3</v></c></row><row r="2" spans="1:3" ht="20"><c r="A2"><v>4</v></c></row>'.
	sheet insertColumns: 2 before: 2.
	self assert: (sheet at: 'E1') equals: 3.
	self assert: (sheet at: 'C1') equals: nil.
	self
		assert: (self rowsOf: (self rereadSheet: sheet))
		equals:
		'<row r="1" spans="1:5"><c r="A1"><v>1</v></c><c r="E1" s="0"><v>3</v></c></row><row r="2" spans="1:3" ht="20"><c r="A2"><v>4</v></c></row>'
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testMergedAreasAndBreaks [

	| xml |
	xml := '<sheetData/><mergeCells count="3"><mergeCell ref="A1:A2"/><mergeCell ref="B1:C1"/><mergeCell ref="E1:F2"/></mergeCells><colBreaks count="1" manualBreakCount="1"><brk id="4" max="9" man="1"/></colBreaks>'.
	self
		assert: (self frameAfter: [ :sheet | sheet removeColumn: 'C' ] in: xml)
		equals:
		'<sheetData/><mergeCells count="2"><mergeCell ref="A1:A2"/><mergeCell ref="D1:E2"/></mergeCells><colBreaks count="1" manualBreakCount="1"><brk id="3" max="9" man="1"/></colBreaks></worksheet>'.
	self
		assert: (self frameAfter: [ :sheet | sheet insertColumns: 1 before: 'C' ] in: xml)
		equals:
		'<sheetData/><mergeCells count="3"><mergeCell ref="A1:A2"/><mergeCell ref="B1:D1"/><mergeCell ref="F1:G2"/></mergeCells><colBreaks count="1" manualBreakCount="1"><brk id="5" max="9" man="1"/></colBreaks></worksheet>'
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testNamesFollow [
	"The titles are the columns A to B and the rows 1 to 2."

	| book |
	book := XLSXBookFixture new
		        rows: '<row r="1"><c r="C1"><v>5</v></c></row>';
		        epilogue:
			        '<definedNames><definedName name="_xlnm.Print_Area" localSheetId="0">Sheet1!$A$1:$C$9</definedName><definedName name="_xlnm.Print_Titles" localSheetId="0">Sheet1!$A:$B,Sheet1!$1:$2</definedName><definedName name="total">Sheet1!$C$1</definedName></definedNames>';
		        workbook.
	self assertRefused: [ book sheets first removeColumn: 'C' ] in: book because: 'total'.
	self assertRefused: [ book sheets first removeColumnsFrom: 'A' to: 'B' ] in: book because: '_xlnm.Print_Titles'.
	book sheets first insertColumns: 1 before: 'B'.
	self
		assert: ((self reread: book) names collect: [ :each | each formula ] as: Array)
		equals: #( 'Sheet1!$A$1:$D$9' 'Sheet1!$A:$C,Sheet1!$1:$2' 'Sheet1!$D$1' )
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testRemoveColumns [

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="A1"><v>1</v></c><c r="B1"><v>2</v></c><c r="C1"><v>3</v></c></row><row r="2"><c r="B2"><v>4</v></c></row>'.
	sheet removeColumn: 'B'.
	self
		assert: (self rowsOf: (self rereadSheet: sheet))
		equals: '<row r="1"><c r="A1"><v>1</v></c><c r="B1"><v>3</v></c></row><row r="2"></row>'.
	sheet removeColumnsFrom: 1 to: 16384.
	self assert: (self rereadSheet: sheet) asArrays equals: #(  )
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testResultsThatMayBeWrongAreRemoved [
	"Only the sum covers the new column. The third formula says where its cell is."

	| sheet |
	sheet := self sheetWithRows:
		         '<row r="1"><c r="C1"><v>1</v></c></row><row r="2"><c r="A2"><f>COLUMNS(A1:C1)</f><v>3</v></c><c r="C2"><f>C1+1</f><v>2</v></c><c r="D2"><f>COLUMN(C1)</f><v>3</v></c><c r="E2"><f>A2*2</f><v>6</v></c></row>'.
	sheet insertColumns: 1 before: 'B'.
	sheet := self rereadSheet: sheet.
	self assert: (sheet at: 'A2') equals: nil.
	self assert: (sheet at: 'D2') equals: 2.
	self assert: (sheet at: 'E2') equals: nil.
	self assert: (sheet at: 'F2') equals: nil
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testRulesFollow [

	self
		assert: (self
				 frameAfter: [ :sheet | sheet insertColumns: 1 before: 'B' ]
				 in:
				 '<sheetData/><conditionalFormatting sqref="B2:B9"><cfRule type="expression" priority="1"><formula>$C2&gt;$A$1</formula></cfRule></conditionalFormatting><dataValidations count="1"><dataValidation type="list" sqref="D4"><formula1>$E$4:$E$8</formula1></dataValidation></dataValidations>')
		equals:
		'<sheetData/><conditionalFormatting sqref="C2:C9"><cfRule type="expression" priority="1"><formula>$D2&gt;$A$1</formula></cfRule></conditionalFormatting><dataValidations count="1"><dataValidation type="list" sqref="E4"><formula1>$F$4:$F$8</formula1></dataValidation></dataValidations></worksheet>'
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testSharedFormula [
	"The cells of a shared formula have one text. When a new column comes between them, each cell gets its own."

	| rows |
	rows := '<row r="1"><c r="A1"><v>1</v></c><c r="B1"><f t="shared" ref="B1:D1" si="0">A1*2</f></c><c r="C1"><f t="shared" si="0"/></c><c r="D1"><f t="shared" si="0"/></c></row>'.
	self assert: (self formulasAfter: [ :sheet | sheet insertColumns: 1 before: 'A' ] in: rows) equals: 'C1=B1*2 D1=C1*2 E1=D1*2'.
	self assert: (self formulasAfter: [ :sheet | sheet insertColumns: 1 before: 'C' ] in: rows) equals: 'B1=A1*2 D1=B1*2 E1=D1*2'.
	self assert: (self formulasAfter: [ :sheet | sheet insertColumns: 1 before: 'E' ] in: rows) equals: 'B1=A1*2 C1=B1*2 D1=C1*2'.
	self assert: (self formulasAfter: [ :sheet | sheet removeColumn: 'D' ] in: rows) equals: 'B1=A1*2 C1=B1*2'
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testStylesOfColumns [
	"A column keeps its style, its width and its group when it moves. A new column has none of them, unless it comes between two columns that share them."

	| xml |
	xml := '<cols><col min="2" max="2" width="9" style="1" customWidth="1"/><col min="3" max="3" width="4" collapsed="1"/><col min="16384" max="16384" width="2"/></cols><sheetData/>'.
	self
		assert: (self frameAfter: [ :sheet | sheet insertColumns: 2 before: 'C' ] in: xml)
		equals:
		'<cols><col min="2" max="2" width="9" style="1" customWidth="1"/><col min="5" max="5" width="4" collapsed="1"/></cols><sheetData/></worksheet>'
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testTableGetsAColumn [

	| sheet table |
	sheet := self newSheet.
	sheet addRows: #( #( 'Item' 'May' 'Column1' ) #( 'x' 1 2 ) ).
	sheet addTableNamed: 'Sales' area: 'A1:C2'.
	sheet at: 'E1' putFormula: 'SUM(Sales[Column1])'.
	sheet insertColumns: 1 before: 'C'.
	sheet := self rereadSheet: sheet.
	table := sheet tables first.
	self assert: table area asString equals: 'A1:D2'.
	self assert: table columnNames equals: #( 'Item' 'May' 'Column2' 'Column1' ).
	self assert: (sheet at: 'C1') equals: 'Column2'.
	self assert: (table columnElements collect: [ :each | each integerAt: #id ] as: Set) size equals: 4.
	self assertRefused: [ sheet removeColumn: 'D' ] in: sheet workbook because: 'Sales[Column1]'.
	sheet removeColumn: 'C'.
	self assert: (self rereadSheet: sheet) tables first columnNames equals: #( 'Item' 'May' 'Column1' ).
	self assertRefused: [ sheet removeColumnsFrom: 'A' to: 'C' ] in: sheet workbook because: 'Sales'
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testTableOutOfTheSheet [
	"The table has no cells here. It is refused before its new columns get names."

	| book sheet |
	book := XLSXBookFixture new
		        sheet: 'Data' with: '<sheetData/><tableParts count="1"><tablePart r:id="rId1"/></tableParts>';
		        relationshipsOfSheet: 1 are: { ('table' -> '../tables/table1.xml') };
		        part: 'xl/tables/table1.xml'
		        type: 'openxmlformats-officedocument.spreadsheetml.table+xml'
		        contents:
			        '<table xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" id="1" name="T" displayName="T" ref="A1:B9"><tableColumns count="2"><tableColumn id="1" name="a"/><tableColumn id="2" name="b"/></tableColumns></table>';
		        workbook.
	sheet := book sheets first.
	self
		assertRefused: [ sheet insertColumns: (10 raisedTo: 9) before: 'B' ]
		in: book
		because: 'the table ''T'' would leave the sheet'.
	self assertRefused: [ sheet insertColumns: 16383 before: 'B' ] in: book because: 'the table ''T'' would leave the sheet'.
	self assert: (sheet planToInsertColumns: 3 before: 'B') isPossible
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testWhatIsChangedAndRemoved [
	"The sort order gets a smaller area, then goes with its only column."

	| book |
	book := self workbookWith: '<sheetData/><sortState ref="A2:E38"><sortCondition ref="A2:A38"/></sortState><pageMargins/>'.
	book sheets first removeColumnsFrom: 'A' to: 'B'.
	self assert: ((self sourceOf: book sheets first) includesSubstring: '<sheetData/><pageMargins/>')
]

{ #category : 'tests' }
XLSXColumnMoveTest >> testWidthsAndGroups [
	"A group of columns that the new one cuts holds it too. The one after it moves."

	| xml |
	xml := '<cols><col min="1" max="1" width="9"/><col min="2" max="4" width="5" hidden="1" outlineLevel="1"/><col min="6" max="16384" width="7"/></cols><sheetData/>'.
	self
		assert: (self frameAfter: [ :sheet | sheet insertColumns: 1 before: 'C' ] in: xml)
		equals:
		'<cols><col min="1" max="1" width="9"/><col min="2" max="5" width="5" hidden="1" outlineLevel="1"/><col min="7" max="16384" width="7"/></cols><sheetData/></worksheet>'.
	self
		assert: (self frameAfter: [ :sheet | sheet removeColumnsFrom: 'A' to: 'C' ] in: xml)
		equals:
		'<cols><col min="1" max="1" width="5" hidden="1" outlineLevel="1"/><col min="3" max="16384" width="7"/></cols><sheetData/></worksheet>'
]
