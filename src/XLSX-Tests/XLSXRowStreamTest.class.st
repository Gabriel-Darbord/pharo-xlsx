"
I test the sheets whose rows are made when the workbook is written.
"
Class {
	#name : 'XLSXRowStreamTest',
	#superclass : 'XLSXTestCase',
	#category : 'XLSX-Tests-Tests',
	#package : 'XLSX-Tests',
	#tag : 'Tests'
}

{ #category : 'private' }
XLSXRowStreamTest >> sheetWith: aBlock [

	^ self newSheet
		  writeRowsWith: aBlock;
		  yourself
]

{ #category : 'tests' }
XLSXRowStreamTest >> testCellsCannotBeRead [

	| sheet |
	sheet := self sheetWith: [ :rows | rows nextPut: #( 1 ) ].
	self should: [ sheet at: 'A1' ] raise: XLSXEditError.
	self should: [ sheet at: 'A1' put: 2 ] raise: XLSXEditError.
	self should: [ sheet rowsDo: [ :row |  ] ] raise: XLSXEditError.
	self should: [ sheet insertRows: 1 before: 1 ] raise: XLSXEditError
]

{ #category : 'tests' }
XLSXRowStreamTest >> testFormulas [

	| sheet book |
	sheet := self sheetWith: [ :rows |
			         rows nextPut: {
					         1.
					         'A1+1' asXLSXFormula } ].
	book := self reread: sheet workbook.
	self assert: (book sheets first formulaAt: 'B1') equals: 'A1+1'.
	self assert: (book part contents utf8Decoded includesSubstring: 'fullCalcOnLoad="1"')
]

{ #category : 'tests' }
XLSXRowStreamTest >> testLayoutAroundTheRows [

	| sheet read |
	sheet := self sheetWith: [ :rows | rows nextPutAll: #( #( 'a' 'b' ) #( 1 2 ) ) ].
	sheet
		widthOfColumn: 'A' put: 30;
		freezeRows: 1 columns: 0;
		filterArea: 'A1:B2'.
	read := self rereadSheet: sheet.
	self assert: (read widthOfColumn: 'A') equals: 30.
	self assert: read frozenRows equals: 1.
	self assert: read filterArea asString equals: 'A1:B2'.
	self assert: (read at: 'B2') equals: 2
]

{ #category : 'tests' }
XLSXRowStreamTest >> testLimits [

	self should: [ (self sheetWith: [ :rows | rows nextPut: (Array new: 16385) ]) workbook bytes ] raise: XLSXValueError.
	self
		should: [
				(self sheetWith: [ :rows |
						 rows
							 skip: 1048576;
							 nextPut: #( 1 ) ]) workbook bytes ]
		raise: XLSXValueError.
	self should: [ (self sheetWith: [ :rows | rows skip: -1 ]) workbook bytes ] raise: XLSXValueError.
	self should: [ (self sheetWith: [ :rows | rows nextPut: { Object new } ]) workbook bytes ] raise: XLSXValueError
]

{ #category : 'tests' }
XLSXRowStreamTest >> testNewValuesOfUnknownKinds [

	| sheet |
	sheet := self newSheet.
	self should: [ sheet at: 'A1' put: Object new ] raise: XLSXValueError.
	self assert: (sheet at: 'A1') isNil
]

{ #category : 'tests' }
XLSXRowStreamTest >> testRowsComeBack [

	| sheet |
	sheet := self sheetWith: [ :rows |
			         rows nextPut: #( 'a' nil 3 ).
			         rows nextPutAll: #( #( 1.5 true ) #(  ) #( nil 'b' ) ) ].
	self assert: (self rereadSheet: sheet) asArrays equals: #( #( 'a' nil 3 ) #( 1.5 true nil ) #( nil nil nil ) #( nil 'b' nil ) )
]

{ #category : 'tests' }
XLSXRowStreamTest >> testSheetWithRowsIsRefused [

	| sheet |
	sheet := self newSheet.
	sheet at: 'A1' put: 1.
	self should: [ sheet writeRowsWith: [ :rows |  ] ] raise: XLSXEditError.
	self assert: ((self rereadSheet: sheet) at: 'A1') equals: 1
]

{ #category : 'tests' }
XLSXRowStreamTest >> testSkip [

	| sheet number |
	sheet := self sheetWith: [ :rows |
			         rows skip: 2.
			         rows nextPut: #( 1 ).
			         number := rows number ].
	self assert: ((self rereadSheet: sheet) at: 'A3') equals: 1.
	self assert: number equals: 3
]

{ #category : 'tests' }
XLSXRowStreamTest >> testStylesAndDates [
	"The style is made while the rows are written, and the styles come after them in the file."

	| sheet read |
	sheet := self newSheet.
	sheet writeRowsWith: [ :rows |
			rows styles: { (sheet workbook styles at: 0) withBold }.
			rows nextPut: {
					'a'.
					(Date year: 2024 month: 2 day: 29) } ].
	read := self rereadSheet: sheet.
	self assert: ((read styleAt: 'A1') font elementNamed: #b) isNotNil.
	self assert: (read at: 'B1') dayOfMonth equals: 29.
	self assert: (read styleAt: 'B1') numberFormat code equals: 'yyyy-mm-dd'
]

{ #category : 'tests' }
XLSXRowStreamTest >> testTheBlockRunsAtEachWriting [

	| sheet count |
	count := 0.
	sheet := self sheetWith: [ :rows | rows nextPut: { (count := count + 1) } ].
	self assert: ((self rereadSheet: sheet) at: 'A1') equals: 1.
	self assert: ((self rereadSheet: sheet) at: 'A1') equals: 2
]
