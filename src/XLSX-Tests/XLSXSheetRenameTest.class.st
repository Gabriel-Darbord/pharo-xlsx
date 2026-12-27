"
I test that a sheet gets another name, and that all that names it follows.
"
Class {
	#name : 'XLSXSheetRenameTest',
	#superclass : 'XLSXTestCase',
	#category : 'XLSX-Tests-Tests',
	#package : 'XLSX-Tests',
	#tag : 'Tests'
}

{ #category : 'support' }
XLSXSheetRenameTest >> afterRenaming: aName to: anotherName in: aFormula [
	"The formula of the first sheet when the second one, with the first name, got the other name."

	| book |
	book := XLSXBookFixture new
		        rows: '';
		        sheet: aName with: '<sheetData/>';
		        workbook.
	book sheets first at: 'A1' putFormula: aFormula.
	book renameSheet: book sheets second to: anotherName.
	book := self reread: book.
	self assert: book sheets second name equals: anotherName.
	^ book sheets first formulaAt: 'A1'
]

{ #category : 'support' }
XLSXSheetRenameTest >> assertOneSheet: aString after: aBlock contains: anotherString [
	"The workbook has one sheet, Data, that holds the XML. It becomes the sheet June."

	| book |
	book := self workbookWith: aString.
	book renameSheet: book sheets first to: 'June'.
	self assert: ((aBlock value: (self reread: book)) includesSubstring: anotherString)
]

{ #category : 'support' }
XLSXSheetRenameTest >> letters: someNumbers [
	"The text with these numbers in Unicode."

	^ someNumbers collect: [ :each | each asCharacter ] as: String
]

{ #category : 'tests' }
XLSXSheetRenameTest >> testBadNames [

	| book before |
	book := XLSXBookFixture new
		        rows: '';
		        rows: '';
		        workbook.
	before := book bytes.
	#( '' 'SHEET2' 'a:b' 'history' '''x' ) do: [ :each |
		self should: [ book renameSheet: book sheets first to: each ] raise: XLSXValueError ].
	self should: [ book renameSheet: self newSheet to: 'x' ] raise: XLSXValueError.
	self assert: book bytes equals: before
]

{ #category : 'tests' }
XLSXSheetRenameTest >> testCaseOnly [
	"A word that already has the new spelling stays as it is."

	self assert: (self afterRenaming: 'May' to: 'MAY' in: 'May!A1+MAY!B1') equals: 'MAY!A1+MAY!B1'
]

{ #category : 'tests' }
XLSXSheetRenameTest >> testCaseOnlyInOtherAlphabets [
	"A French and a Greek name. Quotes are never wrong around letters like these."

	{
		(#( 233 116 233 ) -> #( 201 84 201 )).
		(#( 948 949 943 947 956 945 ) -> #( 916 917 906 915 924 913 )) } do: [ :each |
			| old new |
			old := self letters: each key.
			new := self letters: each value.
			self
				assert: (self afterRenaming: old to: new in: ('{1}!A1+{2}!B1' format: {
								  old.
								  new }))
				equals: ('''{1}''!A1+{1}!B1' format: { new }) ]
]

{ #category : 'tests' }
XLSXSheetRenameTest >> testChartsFollow [

	| book text |
	book := self
		        workbookWithDrawing: ''
		        chart: '(Data!$A$3:$A$9,Data!$C$3)</c:f><c:pivotSource><c:name>[Book1.xlsx]Data!Pivot</c:name></c:pivotSource><c:f>1'.
	book renameSheet: book sheets first to: 'Q&A''s'.
	text := self textOf: 'xl/charts/chart1.xml' in: book.
	self assert: (text includesSubstring: '<c:f>(''Q&amp;A''''s''!$A$3:$A$9,''Q&amp;A''''s''!$C$3)</c:f>').
	self assert: (text includesSubstring: '<c:name>[Book1.xlsx]Q&amp;A''s!Pivot</c:name>')
]

{ #category : 'tests' }
XLSXSheetRenameTest >> testDrawingLinksFollow [

	| book |
	book := self workbookWithDrawing: '' chart: '1'.
	(book package partNamed: 'xl/drawings/_rels/drawing1.xml.rels') contents:
		'<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="hyperlink" Target="#Data!A1"/><Relationship Id="rId2" Type="hyperlink" Target="#Other!A1"/><Relationship Id="rId3" Type="hyperlink" Target="http://example.org/#Data!A1" TargetMode="External"/></Relationships>'
			utf8Encoded.
	book renameSheet: book sheets first to: 'Next month'.
	self
		assert:
			(((XLSXDocument on: (self textOf: 'xl/drawings/_rels/drawing1.xml.rels' in: book) utf8Encoded) root elements collect: [ :each |
				  each attributeAt: #Target ]) as: Array)
		equals: #( '#''Next%20month''!A1' '#Other!A1' 'http://example.org/#Data!A1' )
]

{ #category : 'tests' }
XLSXSheetRenameTest >> testEverythingElseStays [
	"Only the workbook and the sheet with a formula change. The order in which Excel computed them stays right."

	| book parts before |
	book := XLSXBookFixture new
		        rows: '<row r="1"><c r="A1"><v>1</v></c></row>';
		        rows: '<row r="1"><c r="A1"><f>Sheet1!A1</f><v>1</v></c></row>';
		        rows: '<row r="1"><c r="A1"><f>Sheet2!A1</f><v>1</v></c></row>';
		        workbook.
	before := self reread: book.
	self
		assert: (book planToRenameSheet: book sheets first to: 'May') partNames asArray
		equals: #( 'xl/workbook.xml' 'xl/worksheets/sheet2.xml' ).
	book renameSheet: book sheets first to: 'May'.
	book := self reread: book.
	parts := before package parts reject: [ :each | (book package partNamed: each name) contents = each contents ].
	self assertCollection: (parts collect: [ :each | each name ]) hasSameElements: #( 'xl/workbook.xml' 'xl/worksheets/sheet2.xml' ).
	self assert: (book sheets second at: 'A1') equals: 1.
	self assert: book sheets first identifier equals: 1
]

{ #category : 'tests' }
XLSXSheetRenameTest >> testFormulaThatWouldBeTooLong [
	"Excel does not open a formula with more than 8192 characters."

	| book |
	book := XLSXBookFixture new
		        rows: '';
		        rows: '';
		        workbook.
	book sheets first at: 'A1' putFormula: ('+' join: ((1 to: 800) collect: [ :each | 'Sheet2!A1' ])).
	self
		assertRefused: [ book renameSheet: book sheets second to: 'The month of June' ]
		in: book
		because: 'more than 8192 characters'.
	self assert: (book planToRenameSheet: book sheets second to: 'June') isPossible
]

{ #category : 'tests' }
XLSXSheetRenameTest >> testFormulasFollow [
	"Strings, other workbooks and names that only begin in the same way stay."

	| cases |
	cases := {
		         ('SUM(May!A1:B2)*may!$C$1' -> 'SUM(June!A1:B2)*June!$C$1').
		         ('"May!A1"&May!A1&"it''s May!A1"' -> '"May!A1"&June!A1&"it''s May!A1"').
		         ('[1]May!A1+''[2]May''!A1+[0]!May' -> '[1]May!A1+''[2]May''!A1+[0]!May').
		         ('Maybe!A1+May_!A1+''A May''!A1' -> 'Maybe!A1+May_!A1+''A May''!A1').
		         ('SUM(Sheet1:May!A1)' -> 'SUM(Sheet1:June!A1)').
		         ('May!rate*2+May!#REF!' -> 'June!rate*2+June!#REF!').
		         ('SUM(May!A:A,May!1:1)' -> 'SUM(June!A:A,June!1:1)').
		         ('INDIRECT("May!A1")' -> 'INDIRECT("May!A1")').
		         ('''May''!A1' -> 'June!A1') }.
	cases do: [ :each | self assert: (self afterRenaming: 'May' to: 'June' in: each key) equals: each value ]
]

{ #category : 'tests' }
XLSXSheetRenameTest >> testLinksFollow [
	"A link shows a place, a name of the workbook or another file."

	self
		assertOneSheet:
		'<sheetData/><hyperlinks><hyperlink ref="A1" location="Data!A1" display="Data!A1"/><hyperlink ref="A2" location="''Data''!B1:C2"/><hyperlink ref="A3" location="total"/><hyperlink ref="A4" r:id="rId1" location="Data!A1"/></hyperlinks>'
		after: [ :book | self sourceOf: book sheets first ]
		contains:
		'<hyperlink ref="A1" location="June!A1" display="Data!A1"/><hyperlink ref="A2" location="June!B1:C2"/><hyperlink ref="A3" location="total"/><hyperlink ref="A4" r:id="rId1" location="Data!A1"/>'
]

{ #category : 'tests' }
XLSXSheetRenameTest >> testNameThatAFormulaAlreadyUses [
	"The formula has no cells. It would find some all at once."

	| book |
	book := XLSXBookFixture new
		        rows: '<row r="1"><c r="A1"><f>june!B1</f></c></row>';
		        rows: '';
		        workbook.
	self assertRefused: [ book renameSheet: book sheets second to: 'June' ] in: book because: 'already names a sheet ''June'''.
	self assert: (book planToRenameSheet: book sheets second to: 'July') isPossible
]

{ #category : 'tests' }
XLSXSheetRenameTest >> testNamesAndRulesFollow [

	| book source |
	book := XLSXBookFixture new
		        sheet: 'May'
		        with:
			        '<sheetData/><conditionalFormatting sqref="A1:A9"><cfRule type="expression" priority="1"><formula>May!$B1=1</formula></cfRule></conditionalFormatting><dataValidations count="1"><dataValidation type="list" sqref="D4"><formula1>May!$E$4:$E$8</formula1></dataValidation></dataValidations>';
		        epilogue:
			        '<definedNames><definedName name="_xlnm.Print_Titles" localSheetId="0">May!$A:$B,May!$1:$2</definedName><definedName name="May">May!$C$1&amp;"May"</definedName></definedNames>';
		        workbook.
	book renameSheet: book sheets first to: '6'.
	book := self reread: book.
	self assert: (book names collect: [ :each | each name -> each formula ] as: Array) equals: {
			('_xlnm.Print_Titles' -> '''6''!$A:$B,''6''!$1:$2').
			('May' -> '''6''!$C$1&"May"') }.
	self assert: book names first sheet name equals: '6'.
	source := self sourceOf: book sheets first.
	self assert: (source includesSubstring: '<formula>''6''!$B1=1</formula>').
	self assert: (source includesSubstring: '<formula1>''6''!$E$4:$E$8</formula1>')
]

{ #category : 'tests' }
XLSXSheetRenameTest >> testOtherAlphabets [
	"May in Russian and June in Chinese."

	| may june |
	may := self letters: #( 1052 1072 1081 ).
	june := self letters: #( 20845 26376 ).
	self assert: (self afterRenaming: may to: june in: may , '!A1') equals: ('''{1}''!A1' format: { june }).
	self assert: (self afterRenaming: june to: 'June' in: june , '!A1') equals: 'June!A1'
]

{ #category : 'tests' }
XLSXSheetRenameTest >> testPartThatIsNotKnown [

	| book |
	book := XLSXBookFixture new
		        sheet: 'May' with: '<sheetData/>';
		        rows: '';
		        part: 'xl/new.xml' type: 'example.new+xml' contents: '<new cells="may!$A$1"/>';
		        workbook.
	self assertRefused: [ book renameSheet: book sheets first to: 'June' ] in: book because: 'the part xl/new.xml names the sheet'.
	self assertRefused: [ book sheets first insertColumns: 1 before: 1 ] in: book because: 'the part xl/new.xml names the sheet'.
	book renameSheet: book sheets second to: 'June'.
	self assert: (self reread: book) sheets second name equals: 'June'
]

{ #category : 'tests' }
XLSXSheetRenameTest >> testPivotTablesFollow [

	| book |
	book := XLSXBookFixture new
		        sheet: 'May' with: '<sheetData/>';
		        part: 'xl/pivotCache/pivotCacheDefinition1.xml'
		        type: 'openxmlformats-officedocument.spreadsheetml.pivotCacheDefinition+xml'
		        contents:
			        '<pivotCacheDefinition xmlns:r="r"><cacheSource type="worksheet"><worksheetSource ref="A1:B9" sheet="May"/><worksheetSource ref="A1:B9" sheet="May" r:id="rId1"/></cacheSource></pivotCacheDefinition>';
		        workbook.
	book renameSheet: book sheets first to: 'My "June"'.
	self
		assert: (self textOf: 'xl/pivotCache/pivotCacheDefinition1.xml' in: book)
		equals:
		'<pivotCacheDefinition xmlns:r="r"><cacheSource type="worksheet"><worksheetSource ref="A1:B9" sheet="My &quot;June&quot;"/><worksheetSource ref="A1:B9" sheet="May" r:id="rId1"/></cacheSource></pivotCacheDefinition>'
]

{ #category : 'tests' }
XLSXSheetRenameTest >> testQuotedNames [
	"A name needs quotes when it has a space, when it begins with a digit, or when it is like an address."

	{
		#( 'It''s May' '''It''''s May''!A1' 'It''s June' '''It''''s June''!A1' ).
		#( 'It''s May' '''it''''s may''!A1' 'June' 'June!A1' ).
		#( 'May' 'May!A1' 'A1' '''A1''!A1' ).
		#( 'May' 'May!A1' 'R1C1' '''R1C1''!A1' ).
		#( 'May' 'May!A1' '2027' '''2027''!A1' ).
		#( 'My May' 'SUM(''Sheet1:My May''!A1)' 'June' 'SUM(Sheet1:June!A1)' ).
		#( 'May' 'SUM(Sheet1:May!A1)' 'My June' 'SUM(''Sheet1:My June''!A1)' ) } do: [ :each |
		self assert: (self afterRenaming: each first to: each third in: each second) equals: each fourth ]
]

{ #category : 'tests' }
XLSXSheetRenameTest >> testResultsThatNameTheSheetAreRemoved [

	| book |
	book := XLSXBookFixture new
		        rows:
			        '<row r="1"><c r="A1"><f>Sheet2!B1+1</f><v>1</v></c><c r="B1"><f>CELL("address",Sheet2!B1)</f><v>1</v></c><c r="C1"><f>INDIRECT("Sheet2!B1")</f><v>1</v></c><c r="D1"><f>C1</f><v>1</v></c></row>';
		        rows: '';
		        workbook.
	book renameSheet: book sheets second to: 'Sheet2'.
	self assert: (self reread: book) sheets first rows first values equals: #( 1 1 1 1 ).
	book renameSheet: book sheets second to: 'June'.
	self assert: (self reread: book) sheets first rows first values equals: #( 1 nil nil nil )
]

{ #category : 'tests' }
XLSXSheetRenameTest >> testTwoSheetsChangeTheirNames [
	"A name in between keeps the two apart."

	| book first second |
	book := XLSXBookFixture new
		        rows: '<row r="1"><c r="A1"><f>Sheet1!B1+Sheet2!B1</f></c></row>';
		        rows: '';
		        workbook.
	first := book sheets first.
	second := book sheets second.
	self should: [ book renameSheet: first to: 'Sheet2' ] raise: XLSXValueError.
	book
		renameSheet: first to: 'x';
		renameSheet: second to: 'Sheet1';
		renameSheet: first to: 'Sheet2'.
	self assert: (book sheetNamed: 'Sheet2') identicalTo: first.
	book := self reread: book.
	self assert: (book sheets first formulaAt: 'A1') equals: 'Sheet2!B1+Sheet1!B1'
]
