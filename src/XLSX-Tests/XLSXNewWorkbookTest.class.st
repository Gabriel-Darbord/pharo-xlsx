"
I test workbooks that are made from nothing.
"
Class {
	#name : 'XLSXNewWorkbookTest',
	#superclass : 'XLSXTestCase',
	#category : 'XLSX-Tests-Tests',
	#package : 'XLSX-Tests',
	#tag : 'Tests'
}

{ #category : 'tests' }
XLSXNewWorkbookTest >> testFormulaAsksForACalculation [

	| sheet |
	sheet := self newSheet.
	sheet
		at: 'A1' put: 2;
		at: 'A2' put: 'A1*2' asXLSXFormula.
	self assert: ((self rereadSheet: sheet) formulaAt: 'A2') equals: 'A1*2'.
	self assert: (sheet workbook part contents utf8Decoded includesSubstring: 'fullCalcOnLoad="1"')
]

{ #category : 'tests' }
XLSXNewWorkbookTest >> testSheetsKeepTheirOrder [

	| book |
	book := XLSXWorkbook new.
	#( 'First' 'Second' 'Third' ) do: [ :each | book addSheetNamed: each ].
	self assert: ((self reread: book) sheets collect: [ :each | each name ] as: Array) equals: #( 'First' 'Second' 'Third' )
]

{ #category : 'tests' }
XLSXNewWorkbookTest >> testStyleOfACell [

	| sheet style |
	sheet := self newSheet.
	style := (sheet workbook styles at: 0) withBold withNumberFormat: '0.00'.
	sheet at: 'A1' put: 5.
	sheet styleAt: 'A1' put: style.
	style := (self rereadSheet: sheet) styleAt: 'A1'.
	self assert: style numberFormat code equals: '0.00'.
	self assert: (style font elementNamed: #b) isNotNil
]

{ #category : 'tests' }
XLSXNewWorkbookTest >> testStylesHaveTheUsualName [
	"openpyxl looks for the styles at this name only."

	self assert: (XLSXWorkbook new package partNamed: 'xl/styles.xml') isNotNil
]

{ #category : 'tests' }
XLSXNewWorkbookTest >> testTwoWorkbooksShareNothing [

	self newSheet at: 'A1' put: 1.
	self assertEmpty: XLSXWorkbook new sheets.
	self assert: (self newSheet at: 'A1') isNil
]

{ #category : 'tests' }
XLSXNewWorkbookTest >> testValuesComeBack [

	| sheet read |
	sheet := self newSheet.
	sheet
		at: 'A1' put: 'caf<e> & ';
		at: 'B2' put: 42;
		at: 'C3' put: 0.1;
		at: 'D4' put: true;
		at: 'E5' put: (Date year: 2024 month: 2 day: 29).
	read := self rereadSheet: sheet.
	self assert: (read at: 'A1') equals: 'caf<e> & '.
	self assert: (read at: 'B2') equals: 42.
	self assert: (read at: 'C3') equals: 0.1.
	self assert: (read at: 'D4').
	self assert: ((read at: 'E5') printString first: 19) equals: '2024-02-29T00:00:00'
]

{ #category : 'tests' }
XLSXNewWorkbookTest >> testWorkbookNeedsASheet [

	self
		should: [ XLSXWorkbook new bytes ]
		raise: XLSXEditError
		whoseDescriptionIncludes: 'needs a sheet'
		description: 'Excel does not open a workbook without sheets'
]

{ #category : 'tests' }
XLSXNewWorkbookTest >> testWriteTwice [

	| sheet |
	sheet := self newSheet.
	sheet at: 'A1' put: 1.
	self assert: sheet workbook bytes equals: sheet workbook bytes.
	sheet at: 'A1' put: 2.
	self assert: ((self rereadSheet: sheet) at: 'A1') equals: 2
]
