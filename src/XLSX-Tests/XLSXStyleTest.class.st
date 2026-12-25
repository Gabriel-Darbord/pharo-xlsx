"
I test how styles are made from other styles and used by cells.
"
Class {
	#name : 'XLSXStyleTest',
	#superclass : 'XLSXTestCase',
	#category : 'XLSX-Tests-Editing',
	#package : 'XLSX-Tests',
	#tag : 'Editing'
}

{ #category : 'tests' }
XLSXStyleTest >> testCellsShareEqualStyles [

	| workbook sheet |
	workbook := (XLSXBookFixture new
		             formats: #( '0.0' );
		             rows: '') workbook.
	sheet := workbook sheets first.
	1 to: 5 do: [ :each |
			sheet at: 1 @ each put: 1.5.
			sheet styleAt: 1 @ each put: (sheet styleAt: 1 @ each) withBold.
			sheet styleAt: 2 @ each put: ((sheet styleAt: 'C9') withNumberFormat: '0.0') ].
	self assert: (sheet cellAt: 'A5') styleIndex equals: 2.
	self assert: (sheet cellAt: 'B5') styleIndex equals: (sheet cellAt: 'B1') styleIndex.
	self assert: (self reread: workbook) styles size equals: workbook styles size.
	self assert: workbook styles size <= 4
]

{ #category : 'tests' }
XLSXStyleTest >> testCopiesAStyle [

	| sheet |
	sheet := (XLSXBookFixture new
		          formats: #( '0' '0.0' );
		          rows: '<row r="1"><c r="A1" s="2"><v>1</v></c><c r="B1"><v>2</v></c></row>';
		          workbook) sheets first.
	sheet copyStyleFrom: 'A1' to: 'B1:B2'.
	self
		assert: (self rowsOf: sheet)
		equals: '<row r="1"><c r="A1" s="2"><v>1</v></c><c r="B1" s="2"><v>2</v></c></row><row r="2"><c r="B2" s="2"/></row>'
]

{ #category : 'tests' }
XLSXStyleTest >> testMakesAStyleFromAnother [

	| workbook style |
	workbook := (XLSXBookFixture new
		             formats: #( 'dd/mm/yy' );
		             rows: '<row r="1"><c r="A1" s="1"><v>1</v></c></row>') workbook.
	workbook sheets first in: [ :sheet |
			sheet
				styleAt: 'A1'
				put:
				((((sheet styleAt: 'A1') withBold withFontColor: Color red) withFillColor: Color yellow) withBorder: #thin) withWrappedText ].
	style := ((self reread: workbook) sheets first cellAt: 'A1') style.
	self assert: style index equals: 2.
	self assert: style numberFormat code equals: 'dd/mm/yy'.
	self assert: (style font elements collect: [ :each | each name ] as: Array) equals: #( b color ).
	self assert: ((style fill elementNamed: #patternFill) elementNamed: #fgColor) attributes first value equals: 'FFFFFF00'.
	self assert: ((style border elementNamed: #left) attributeAt: #style) equals: 'thin'.
	self assert: (style alignment booleanAt: #wrapText)
]

{ #category : 'tests' }
XLSXStyleTest >> testMakesThePartOfTheStyles [

	| workbook |
	workbook := self workbookWithRows: ''.
	self assert: (workbook package partNamed: 'xl/styles.xml') isNil.
	workbook sheets first styleAt: 'A1' put: ((workbook styles at: 0) withNumberFormat: '0.000').
	workbook := self reread: workbook.
	self assert: (workbook sheets first cellAt: 'A1') style numberFormat code equals: '0.000'.
	self assert: workbook styles part contentType equals: 'application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml'
]

{ #category : 'tests' }
XLSXStyleTest >> testRefusesAStyleOfAnotherWorkbook [

	| style |
	style := (self workbookWithRows: '') styles at: 0.
	self should: [ (self sheetWithRows: '') styleAt: 'A1' put: style ] raise: XLSXEditError
]

{ #category : 'tests' }
XLSXStyleTest >> testRefusesUnknownWords [

	| style |
	style := (self workbookWithRows: '') styles at: 0.
	self should: [ style withBorder: #curly ] raise: XLSXValueError.
	self should: [ style withHorizontalAlignment: #up ] raise: XLSXValueError.
	self should: [ style withFontSize: 0 ] raise: XLSXValueError.
	self should: [ style withNumberFormat: '' ] raise: XLSXValueError
]
