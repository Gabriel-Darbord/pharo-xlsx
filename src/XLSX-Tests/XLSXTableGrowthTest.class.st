"
I test that a table gets new rows, and that all that uses its rows uses the new ones too.
"
Class {
	#name : 'XLSXTableGrowthTest',
	#superclass : 'XLSXTestCase',
	#category : 'XLSX-Tests-Tests',
	#package : 'XLSX-Tests',
	#tag : 'Tests'
}

{ #category : 'support' }
XLSXTableGrowthTest >> blankTableWith: aString [
	"A table A1:B2 as Excel saves it when it has no data. The string has more attributes. A formula counts the rows."

	^ self
		  bookWithTable:
			  ('ref="A1:B2" insertRow="1" insertRowShift="1"{1}><autoFilter ref="A1:B2"/><tableColumns count="2"><tableColumn id="1" name="a"/><tableColumn id="2" name="b"><calculatedColumnFormula>A2*2</calculatedColumnFormula></tableColumn></tableColumns>'
				   format: { aString })
		  rows:
		  '<row r="1"><c r="A1" t="str"><v>a</v></c><c r="B1" t="str"><v>b</v></c><c r="D1"><f>COUNTBLANK(Sales[a])</f><v>1</v></c></row><row r="2"><c r="A2"/></row>'
		  more: ''
]

{ #category : 'support' }
XLSXTableGrowthTest >> bookWithColumnFormula: aString more: anotherString rows: anArray to: aNumber [
	"A table A:B from the row 1, with more attributes. The formula is the one of the column B, and its cells double the column A in these rows of data."

	^ self
		  bookWithTable:
			  ('ref="A1:B{1}" {2}><tableColumns count="2"><tableColumn id="1" name="a"/><tableColumn id="2" name="b"><calculatedColumnFormula>{3}</calculatedColumnFormula></tableColumn></tableColumns>'
				   format: {
						   aNumber.
						   anotherString.
						   aString })
		  rows: (String streamContents: [ :stream |
					   anArray do: [ :row |
						   stream nextPutAll: ('<row r="{1}"><c r="A{1}"><v>{1}</v></c><c r="B{1}"><f>A{1}*2</f></c></row>' format: { row }) ] ])
		  more: ''
]

{ #category : 'support' }
XLSXTableGrowthTest >> bookWithTable: aTable rows: rows more: aString [
	"The table is in the file of the only sheet, Data."

	^ XLSXBookFixture new
		  sheet: 'Data' with: ('<sheetData>{1}</sheetData>{2}<tableParts count="1"><tablePart r:id="rId1"/></tableParts>' format: {
						   rows.
						   aString });
		  relationshipsOfSheet: 1 are: { ('table' -> '../tables/table1.xml') };
		  part: 'xl/tables/table1.xml'
		  type: 'openxmlformats-officedocument.spreadsheetml.table+xml'
		  contents:
			  ('<table xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" id="1" name="Sales" displayName="Sales" {1}</table>'
				   format: { aTable });
		  workbook
]

{ #category : 'support' }
XLSXTableGrowthTest >> bookWithTotalsFormula: aString [
	"The data is A2:C3, and the cell C4 has the formula of the totals. The column B sums up as it goes down."

	^ self
		  bookWithTable:
			  ('ref="A1:C4" totalsRowCount="1"><tableColumns count="3"><tableColumn id="1" name="a"/><tableColumn id="2" name="b"><calculatedColumnFormula>N(B1)+A2</calculatedColumnFormula></tableColumn><tableColumn id="3" name="c" totalsRowFunction="custom"><totalsRowFormula>{1}</totalsRowFormula></tableColumn></tableColumns>'
				   format: { aString })
		  rows:
			  ('<row r="1"><c r="A1" t="str"><v>a</v></c><c r="B1" t="str"><v>b</v></c><c r="C1" t="str"><v>c</v></c></row><row r="2"><c r="A2"><v>1</v></c><c r="B2"><f>N(B1)+A2</f></c><c r="C2"><v>1</v></c></row><row r="3"><c r="A3"><v>1</v></c><c r="B3"><f>N(B2)+A3</f></c><c r="C3"><v>1</v></c></row><row r="4"><c r="C4"><f>{1}</f></c></row>'
				   format: { aString })
		  more: ''
]

{ #category : 'support' }
XLSXTableGrowthTest >> plainSheet [
	"A table A1:C3 with nothing below it."

	| sheet |
	sheet := self newSheet.
	sheet addRows: #( #( 'Item' 'May' 'June' ) #( 'Tea' 1 2 ) #( 'Milk' 3 4 ) ).
	sheet addTableNamed: 'Sales' area: 'A1:C3'.
	^ sheet
]

{ #category : 'support' }
XLSXTableGrowthTest >> setNoColumnFormulaIn: aSheet [
	"A formula that uses the row above cannot follow when a row comes between."

	| document table |
	table := aSheet tables first.
	document := table part document.
	document removeElement: (table columnElements second elementNamed: #calculatedColumnFormula)
]

{ #category : 'tests' }
XLSXTableGrowthTest >> testAddDictionaries [

	| sheet |
	sheet := self plainSheet.
	sheet tables first addDictionaries: {
			{
				('June' -> 5).
				('Item' -> 'Bread') } asDictionary.
			{ (#May -> 6) } asDictionary }.
	sheet := self rereadSheet: sheet.
	self assert: (sheet asArrays last: 2) equals: #( #( 'Bread' nil 5 ) #( nil 6 nil ) ).
	self should: [ sheet tables first addDictionaries: { { ('July' -> 1) } asDictionary } ] raise: XLSXValueError
]

{ #category : 'tests' }
XLSXTableGrowthTest >> testAddRowsBelow [
	"The cells below are free, so nothing moves. The note beside the table stays too."

	| sheet table |
	sheet := self plainSheet.
	sheet at: 'E5' put: 'note'.
	table := sheet tables first.
	table addRow: #( 'Bread' 5 6 ).
	table addRows: {
			#( 'Jam' 7 ).
			{
				'Rice'.
				(XLSXFormula text: '1+1') } }.
	sheet := self rereadSheet: sheet.
	table := sheet tables first.
	self assert: table area asString equals: 'A1:C6'.
	self assert: ((self textOf: 'xl/tables/table1.xml' in: sheet workbook) includesSubstring: '<autoFilter ref="A1:C6"/>').
	self assert: (sheet at: 'E5') equals: 'note'.
	self assert: (sheet asArrays collect: [ :each | each first ]) equals: #( 'Item' 'Tea' 'Milk' 'Bread' 'Jam' 'Rice' ).
	self assert: (sheet at: 'C4') equals: 6.
	self assert: (sheet formulaAt: 'B6') equals: '1+1'
]

{ #category : 'tests' }
XLSXTableGrowthTest >> testAddRowsBetween [
	"The cell below the table is not free, so the sheet gets whole new rows."

	| sheet |
	sheet := self plainSheet.
	sheet at: 'B5' put: 'below'.
	sheet at: 'E1' putFormula: 'B5&SUM(B2:B3)'.
	sheet tables first addRow: #( 'Bread' ).
	self assert: (sheet at: 'B5') equals: 'below'.
	sheet tables first addRows: #( #( 'Jam' 7 ) #( 'Rice' 8 ) ).
	sheet := self rereadSheet: sheet.
	self assert: (sheet at: 'B7') equals: 'below'.
	self assert: (sheet formulaAt: 'E1') equals: 'B7&SUM(B2:B6)'
]

{ #category : 'tests' }
XLSXTableGrowthTest >> testBadValues [

	| sheet table before |
	sheet := self plainSheet.
	table := sheet tables first.
	before := sheet workbook bytes.
	{
		#( 1 2 3 4 ).
		{ Float nan }.
		{ (XLSXFormula text: 'SUM(') } } do: [ :each | self should: [ table addRow: each ] raise: XLSXValueError ].
	self should: [ table planToAddRows: #(  ) ] raise: XLSXValueError.
	table addRows: #(  ).
	self assert: sheet workbook bytes equals: before
]

{ #category : 'tests' }
XLSXTableGrowthTest >> testBlankRowGetsAValue [
	"Any cell in it makes it a row as the others. A second blank row does too."

	{
		[ :sheet | sheet at: 'A2' put: 5 ].
		[ :sheet | sheet at: 'B2' putFormula: '1+1' ].
		[ :sheet | sheet insertRows: 1 before: 2 ] } do: [ :each |
			| book table |
			book := self blankTableWith: ''.
			each value: book sheets first.
			self deny: ((self textOf: 'xl/tables/table1.xml' in: book) includesSubstring: 'insertRow').
			table := book sheets first tables first.
			self assert: table dataArea lastRow equals: table area lastRow.
			table addRow: #( 6 ).
			self assert: (book sheets first at: 1 @ table area lastRow) equals: 6.
			self deny: table area lastRow equals: 2 ].
	{
		[ :sheet | sheet at: 'A2' put: nil ].
		[ :sheet | sheet at: 'E2' put: 5 ].
		[ :sheet | sheet insertRows: 1 before: 1 ] } do: [ :each |
			| book |
			book := self blankTableWith: ''.
			each value: book sheets first.
			self assert: ((self textOf: 'xl/tables/table1.xml' in: book) includesSubstring: 'insertRow="1"') ]
]

{ #category : 'tests' }
XLSXTableGrowthTest >> testCalculatedColumnsAndTotals [

	| book sheet |
	book := self totalsBook.
	book sheets first tables first addRows: #( #( 'Bread' 5 ) #( 'Jam' 7 1 ) ).
	book := self reread: book.
	sheet := book sheets first.
	self assert: sheet tables first area asString equals: 'A1:D6'.
	self
		assert: (self formulasOf: sheet)
		equals:
		'C2=Sales[[#This Row],[Price]]*0.2 D2=B2/SUM($B$2:$B$5) C3=Sales[[#This Row],[Price]]*0.2 D3=B3/SUM($B$2:$B$5) C4=Sales[[#This Row],[Price]]*0.2 D4=B4/SUM($B$2:$B$5) D5=B5/SUM($B$2:$B$5) B6=SUBTOTAL(109,Sales[Price]) A8=B6*2 B8=1+1'.
	self assert: (sheet at: 'C5') equals: 1.
	self assert: (sheet at: 'A6') equals: 'Total'.
	self assert: (sheet at: 'B6') equals: nil.
	self assert: (sheet at: 'A8') equals: nil.
	self assert: (sheet at: 'B8') equals: 2.
	self assert: ((self textOf: 'xl/tables/table1.xml' in: book) includesSubstring: '<autoFilter ref="A1:D5"/>').
	self assert: ((self textOf: 'xl/tables/table1.xml' in: book) includesSubstring:
			 '<calculatedColumnFormula>B2/SUM($B$2:$B$5)</calculatedColumnFormula>')
]

{ #category : 'tests' }
XLSXTableGrowthTest >> testColumnFormulaAfterNewFirstRow [
	"The formula of a column is for the first row of data, and a new row below the headers becomes this row. A table without headers does not take a new row before its first one."

	#( #( '' #( 2 3 ) 3 2 'A2*2' ) #( '' #( 2 3 ) 3 1 'A3*2' ) #( 'totalsRowCount="1"' #( 2 3 ) 4 2 'A2*2' )
	   #( 'headerRowCount="0"' #( 1 2 3 ) 3 1 'A2*2' ) ) do: [ :each |
			| book sheet |
			book := self
				        bookWithColumnFormula: ('A{1}*2' format: { each second first })
				        more: each first
				        rows: each second
				        to: each third.
			book sheets first insertRows: 1 before: each fourth.
			book := self reread: book.
			sheet := book sheets first.
			self assert: ((self textOf: 'xl/tables/table1.xml' in: book) includesSubstring:
					 ('<calculatedColumnFormula>{1}</calculatedColumnFormula>' format: { each last })).
			sheet tables first addRow: #( 5 ).
			self assert: (sheet formulaAt: 'B4') equals: 'A4*2'.
			self assert: (sheet formulaAt: 'B5') equals: 'A5*2' ]
]

{ #category : 'tests' }
XLSXTableGrowthTest >> testColumnFormulaOfTheRowAbove [
	"The formula of a column is for the rows of data, and not for the totals, which move away."

	| book |
	book := self bookWithTotalsFormula: 'SUM(C2:C3)'.
	book sheets first tables first addRow: #( 5 ).
	book := self reread: book.
	self assert: (book sheets first formulaAt: 'B4') equals: 'N(B3)+A4'.
	self assert:
		((self textOf: 'xl/tables/table1.xml' in: book) includesSubstring: '<calculatedColumnFormula>N(B1)+A2</calculatedColumnFormula>')
]

{ #category : 'tests' }
XLSXTableGrowthTest >> testFirstRecordOfABlankTable [
	"Excel shows a blank row in a table without data. It is the place of the first record."

	| book sheet text |
	book := self blankTableWith: ''.
	book sheets first tables first addRow: #( 5 ).
	book := self reread: book.
	sheet := book sheets first.
	self assert: sheet tables first area asString equals: 'A1:B2'.
	self assert: (sheet at: 'A2') equals: 5.
	self assert: (sheet formulaAt: 'B2') equals: 'A2*2'.
	self assert: (sheet at: 'D1') equals: nil.
	text := self textOf: 'xl/tables/table1.xml' in: book.
	self deny: (text includesSubstring: 'insertRow').
	self assert: (text includesSubstring: '<autoFilter ref="A1:B2"/>').
	sheet tables first addRow: #( 6 ).
	self assert: (self reread: book) sheets first tables first area asString equals: 'A1:B3'
]

{ #category : 'tests' }
XLSXTableGrowthTest >> testFormulaOfTheTotals [
	"The table and the cell say the same after each edit."

	#( #( 'SUM(C2:C3)' 'SUM(C2:C5)' 'SUM(C2:C4)' 'SUM(C2:C2)' 'SUM(D2:D3)' )
	   #( 'B4*2+C$3' 'B6*2+C$3' 'B5*2+C$4' 'B3*2+C$2' 'C4*2+D$3' ) #( '$A$2:$C$3' '$A$2:$C$5' '$A$2:$C$4' '$A$2:$C$2' '$A$2:$D$3' ) )
		do: [ :texts |
				{
					[ :sheet | sheet tables first addRows: #( #( 1 ) #( 2 ) ) ].
					[ :sheet |
						sheet at: 'B2' put: 1.
						sheet at: 'B3' put: 1.
						self setNoColumnFormulaIn: sheet.
						sheet insertRows: 1 before: 3 ].
					[ :sheet |
						sheet at: 'B3' put: 1.
						self setNoColumnFormulaIn: sheet.
						sheet removeRow: 2 ].
					[ :sheet | sheet insertColumns: 1 before: 2 ] } with: texts allButFirst do: [ :edit :expected |
						| book sheet |
						book := self bookWithTotalsFormula: texts first.
						edit value: book sheets first.
						book := self reread: book.
						sheet := book sheets first.
						self
							assert: (sheet formulaAt: (XLSXReference row: sheet tables first area lastRow column: sheet tables first area lastColumn))
							equals: expected.
						self assert: ((self textOf: 'xl/tables/table1.xml' in: book) includesSubstring:
								 ('<totalsRowFormula>{1}</totalsRowFormula>' format: { expected })) ] ]
]

{ #category : 'tests' }
XLSXTableGrowthTest >> testFormulasThatUseAllRows [
	"Only a reference to all the rows grows. In the table itself, it needs dollar signs."

	| sheet other |
	sheet := self plainSheet.
	other := sheet workbook addSheetNamed: 'Other'.
	other
		at: 'A1' putFormula: 'SUM(Data!B2:B3)+SUM(Data!$A$1:$C$3)+SUM(Data!B3:B2)';
		at: 'A2' putFormula: 'SUM(Data!B2:B2)+SUM(Data!B3:B3)+SUM(Data!B2:D3)+Data!B3+SUM(B2:B3)+SUM(Data!B:B)';
		at: 'A3' putFormula: 'SUM(Data!B1:B4)+SUM([1]Data!B2:B3)'.
	sheet
		at: 'C2' putFormula: 'SUM(B$2:B3)+SUM(B$2:B$3)';
		at: 'E2' putFormula: 'SUM(B$2:B3)'.
	sheet tables first addRow: #( 'Bread' 5 ).
	self
		assert: (self formulasOf: (self rereadSheet: other))
		equals:
		'A1=SUM(Data!B2:B4)+SUM(Data!$A$1:$C$4)+SUM(Data!B4:B2) A2=SUM(Data!B2:B2)+SUM(Data!B3:B3)+SUM(Data!B2:D3)+Data!B3+SUM(B2:B3)+SUM(Data!B:B) A3=SUM(Data!B1:B4)+SUM([1]Data!B2:B3)'.
	self assert: (self formulasOf: (self rereadSheet: sheet)) equals: 'C2=SUM(B$2:B3)+SUM(B$2:B$4) E2=SUM(B$2:B4)'
]

{ #category : 'tests' }
XLSXTableGrowthTest >> testManyRecordsOfABlankTable [
	"The other records get rows below, or whole rows when something is below."

	| book sheet |
	book := self blankTableWith: ''.
	book sheets first at: 'A3' put: 'below'.
	book sheets first tables first addRows: #( #( 5 ) #( 6 7 ) #( 8 ) ).
	book := self reread: book.
	sheet := book sheets first.
	self assert: sheet tables first area asString equals: 'A1:B4'.
	self assert: ((1 to: 5) collect: [ :row | sheet at: 1 @ row ]) asArray equals: #( 'a' 5 6 8 'below' ).
	self assert: (self formulasOf: sheet) equals: 'D1=COUNTBLANK(Sales[a]) B2=A2*2 B4=A4*2'.
	self deny: ((self textOf: 'xl/tables/table1.xml' in: book) includesSubstring: 'insertRow')
]

{ #category : 'tests' }
XLSXTableGrowthTest >> testNamesAndRulesGrow [
	"The table has one row, and a rule for one of its cells is for the whole column."

	| book |
	book := self
		        bookWithTable:
		        'ref="A1:B2"><tableColumns count="2"><tableColumn id="1" name="a"/><tableColumn id="2" name="b"/></tableColumns>'
		        rows:
		        '<row r="1"><c r="A1" t="str"><v>a</v></c><c r="B1" t="str"><v>b</v></c></row><row r="2"><c r="A2"><v>1</v></c></row>'
		        more:
		        '<conditionalFormatting sqref="B2 A2:B2 A1"><cfRule type="expression" priority="1"><formula>B2&gt;MAX($A$2:$A$2)</formula></cfRule></conditionalFormatting><dataValidations count="1"><dataValidation type="list" sqref="A2"><formula1>$F$1:$F$2</formula1></dataValidation></dataValidations><hyperlinks><hyperlink ref="A2" location="b"/></hyperlinks>'.
	book sheets first tables first addRow: #( 2 ).
	self assert: ((self sourceOf: (self reread: book) sheets first) includesSubstring:
			 '<conditionalFormatting sqref="B2:B3 A2:B3 A1"><cfRule type="expression" priority="1"><formula>B2&gt;MAX($A$2:$A$3)</formula></cfRule></conditionalFormatting><dataValidations count="1"><dataValidation type="list" sqref="A2:A3"><formula1>$F$1:$F$2</formula1></dataValidation></dataValidations><hyperlinks><hyperlink ref="A2" location="b"/></hyperlinks>')
]

{ #category : 'tests' }
XLSXTableGrowthTest >> testRefusals [

	| book sheet |
	book := self
		        bookWithTable:
		        'ref="A1:B2" tableType="queryTable"><tableColumns count="1"><tableColumn id="1" name="a"/></tableColumns>'
		        rows: ''
		        more: ''.
	self
		assertRefused: [ book sheets first tables first addRow: #( 1 ) ]
		in: book
		because: 'The table ''Sales'' did not get new rows: Excel fills it'.
	book := self
		        bookWithTable:
		        'ref="A1:A2"><tableColumns count="1"><tableColumn id="1" name="a"><calculatedColumnFormula array="1">SUM(1)</calculatedColumnFormula></tableColumn></tableColumns>'
		        rows: ''
		        more: ''.
	self assertRefused: [ book sheets first tables first addRow: #( 1 ) ] in: book because: 'array formula'.
	book := self
		        bookWithTable: 'ref="A9:A1048576"><tableColumns count="1"><tableColumn id="1" name="a"/></tableColumns>'
		        rows: ''
		        more: ''.
	self assertRefused: [ book sheets first tables first addRow: #( 1 ) ] in: book because: 'only 1048576 rows'.
	sheet := self plainSheet.
	sheet at: 'E1' put: 'x'.
	sheet addTableNamed: 'Beside' area: 'E1:E9'.
	sheet at: 'A4' put: 'below'.
	self assertRefused: [ sheet tables first addRow: #( 1 ) ] in: sheet workbook because: 'cross the table ''Beside'''.
	sheet at: 'A4' put: nil.
	sheet tables first addRow: #( 1 ).
	self assert: (self rereadSheet: sheet) tables first area asString equals: 'A1:C4'
]

{ #category : 'tests' }
XLSXTableGrowthTest >> testRefusesColumnFormulaOutsideTheSheet [
	"The only row uses the headers above it. Two new rows between them would need a formula that uses the row 0."

	| sheet |
	sheet := (self
		          bookWithColumnFormula: 'N(B1)'
		          more: ''
		          rows: #( 2 )
		          to: 2) sheets first.
	self deny: (sheet planToInsertRows: 1 before: 2) isPossible.
	self assert: (sheet planToInsertRows: 1 before: 1) isPossible.
	self assert: (sheet planToInsertRows: 1 before: 3) isPossible
]

{ #category : 'tests' }
XLSXTableGrowthTest >> testResults [
	"A result that uses the new rows is removed, and the other ones stay."

	| book |
	book := self
		        bookWithTable: 'ref="A1:A2"><tableColumns count="1"><tableColumn id="1" name="a"/></tableColumns>'
		        rows:
		        '<row r="1"><c r="A1" t="str"><v>a</v></c><c r="C1"><f>SUM(Sales[a])</f><v>1</v></c><c r="D1"><f>A2</f><v>1</v></c><c r="E1"><f>COUNTA(A:A)</f><v>2</v></c><c r="F1"><f>C1</f><v>1</v></c><c r="G1"><f>SUM(A2:A2)</f><v>1</v></c></row><row r="2"><c r="A2"><v>1</v></c></row>'
		        more: ''.
	book sheets first tables first addRow: #( 5 ).
	self assert: (self reread: book) sheets first rows first values equals: #( 'a' nil nil 1 nil nil nil )
]

{ #category : 'tests' }
XLSXTableGrowthTest >> testResultsOfAWholeTable [
	"The name of the table alone means its data. A change elsewhere keeps the result, and a change in the data removes it."

	| book |
	book := self
		        bookWithTable: 'ref="A1:A2"><tableColumns count="1"><tableColumn id="1" name="a"/></tableColumns>'
		        rows:
		        '<row r="1"><c r="A1" t="str"><v>a</v></c><c r="C1"><f>SUM(Sales)</f><v>1</v></c></row><row r="2"><c r="A2"><v>1</v></c></row>'
		        more: ''.
	book sheets first at: 'E5' put: 7.
	self assert: (self reread: book) sheets first rows first values equals: #( 'a' nil 1 ).
	book sheets first at: 'A2' put: 2.
	self assert: (self reread: book) sheets first rows first values equals: #( 'a' nil nil )
]

{ #category : 'tests' }
XLSXTableGrowthTest >> testRowsBeforeTheTotals [
	"The rows are added by the sheet, between the data and the totals. The filter follows the data."

	| book text |
	book := self totalsBook.
	book sheets first insertRows: 2 before: 4.
	text := self textOf: 'xl/tables/table1.xml' in: book.
	self assert: (text includesSubstring: 'ref="A1:D6" totalsRowCount="1"><autoFilter ref="A1:D5"/>')
]

{ #category : 'tests' }
XLSXTableGrowthTest >> testStylesOfTheLastRow [
	"The last cell has no format for a date, so the new one gets one."

	| sheet style |
	sheet := self plainSheet.
	sheet at: 'B3' put: (Date year: 2027 month: 1 day: 31).
	style := sheet styleAt: 'B3'.
	sheet tables first addRow: {
			nil.
			(Date year: 2027 month: 2 day: 28).
			(Date year: 2027 month: 3 day: 1) }.
	self assert: (sheet styleAt: 'B4') equals: style.
	sheet := self rereadSheet: sheet.
	self assert: (sheet at: 'B4') equals: '2027-02-28T00:00:00+00:00' asDateAndTime.
	self assert: (sheet at: 'C4') equals: '2027-03-01T00:00:00+00:00' asDateAndTime
]

{ #category : 'support' }
XLSXTableGrowthTest >> totalsBook [
	"The data ends at the row 3, and the totals are at the row 4. The columns C and D have a formula."

	^ self
		  bookWithTable:
		  'ref="A1:D4" totalsRowCount="1"><autoFilter ref="A1:D3"/><tableColumns count="4"><tableColumn id="1" name="Item" totalsRowLabel="Total"/><tableColumn id="2" name="Price" totalsRowFunction="sum"/><tableColumn id="3" name="Tax"><calculatedColumnFormula>Sales[[#This Row],[Price]]*0.2</calculatedColumnFormula></tableColumn><tableColumn id="4" name="Share"><calculatedColumnFormula>B2/SUM($B$2:$B$3)</calculatedColumnFormula></tableColumn></tableColumns>'
		  rows:
		  '<row r="1"><c r="A1" t="str"><v>Item</v></c><c r="B1" t="str"><v>Price</v></c><c r="C1" t="str"><v>Tax</v></c><c r="D1" t="str"><v>Share</v></c></row><row r="2"><c r="A2" t="str"><v>Tea</v></c><c r="B2"><v>1</v></c><c r="C2"><f>Sales[[#This Row],[Price]]*0.2</f><v>0.2</v></c><c r="D2"><f>B2/SUM($B$2:$B$3)</f><v>0.25</v></c></row><row r="3"><c r="A3" t="str"><v>Milk</v></c><c r="B3"><v>3</v></c><c r="C3"><f>Sales[[#This Row],[Price]]*0.2</f><v>0.6</v></c><c r="D3"><f>B3/SUM($B$2:$B$3)</f><v>0.75</v></c></row><row r="4"><c r="A4" t="str"><v>Total</v></c><c r="B4"><f>SUBTOTAL(109,Sales[Price])</f><v>4</v></c></row><row r="6"><c r="A6"><f>B4*2</f><v>8</v></c><c r="B6"><f>1+1</f><v>2</v></c></row>'
		  more: ''
]
