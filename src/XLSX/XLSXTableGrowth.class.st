"
I give a table new rows after its last one. What covers all the rows of the table grows with it: a chart, a rule, or a formula such as SUM(B2:B9) when the data ends at the row 9. When the cells below are free, nothing moves. If not, whole rows are added to the sheet.

	growth := XLSXTableGrowth table: table count: 2 needsRoom: false.
	growth area: (XLSXArea from: 'B2:B9')	""B2:B11, when the data of the table is A2:C9""

Inside the table, only a reference with dollar signs grows. In a sum up to its own row, such as SUM(B$2:B9), the last row is the one of the cell and not the end of the table.
"
Class {
	#name : 'XLSXTableGrowth',
	#superclass : 'XLSXInsertion',
	#instVars : [
		'table',
		'needsRoom',
		'data',
		'headerRow'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'instance creation' }
XLSXTableGrowth class >> table: aTable count: aNumber needsRoom: aBoolean [
	"Without room, the cells below the table are free and nothing moves."

	^ (self
		   sheet: aTable sheet
		   axis: XLSXAxis rows
		   first: aTable dataArea lastRow + 1
		   count: aNumber)
		  setTable: aTable needsRoom: aBoolean;
		  yourself
]

{ #category : 'results' }
XLSXTableGrowth >> applyAfter: aWorkbook [
	"No row comes when the only record goes to the blank row of the table."

	count = 0 ifTrue: [ ^ self ].
	needsRoom
		ifTrue: [ super applyAfter: aWorkbook ]
		ifFalse: [ aWorkbook changed: self changedArea in: sheet ]
]

{ #category : 'places' }
XLSXTableGrowth >> area: anArea [
	"One cell alone, such as the one of a comment, does not grow, even when the table has only this row."

	^ (anArea isOneCell not and: [ self covers: anArea ])
		  ifTrue: [ self grown: anArea ]
		  ifFalse: [ super area: anArea ]
]

{ #category : 'testing' }
XLSXTableGrowth >> covers: anArea [
	"Whether these are all the rows of data of some columns, with their headers or without them."

	^ anArea lastRow = data lastRow and: [
			  (anArea firstRow = data firstRow or: [ anArea firstRow = headerRow ]) and: [
				  data firstColumn <= anArea firstColumn and: [ anArea lastColumn <= data lastColumn ] ] ]
]

{ #category : 'testing' }
XLSXTableGrowth >> dependsOnItsUser: aReference [

	^ needsRoom and: [ super dependsOnItsUser: aReference ]
]

{ #category : 'formulas' }
XLSXTableGrowth >> formula: aString ofTotalsIn: aSheet [
	"The totals are below the data, so all that they sum up grows, with dollar signs or without."

	^ self textOf: (XLSXFormulaScanner tokensOf: aString) with: [ :each | self wordOutsideData: each in: aSheet ]
]

{ #category : 'places' }
XLSXTableGrowth >> grown: anArea [

	^ anArea withRowsFrom: anArea firstRow to: anArea lastRow + count
]

{ #category : 'formulas' }
XLSXTableGrowth >> grownReference: aReference [
	"The same with its lower end after the new rows. The ends may be in any order."

	| place |
	place := aReference area lastRow + count.
	^ aReference last row >= aReference first row
		  ifTrue: [ aReference withFirst: aReference first last: (aReference last withRow: place) ]
		  ifFalse: [ aReference withFirst: (aReference first withRow: place) last: aReference last ]
]

{ #category : 'testing' }
XLSXTableGrowth >> grows: aReference in: aSheet [
	"Whether the reference is to all the rows of data. One to several sheets, or to one cell, is not."

	(aReference isReference and: [ aReference last isNotNil ]) ifFalse: [ ^ false ].
	(aReference sheetNames size > 1 or: [ aReference sheetNames includes: '' ]) ifTrue: [ ^ false ].
	^ (self moves: aReference in: aSheet) and: [ self covers: aReference area ]
]

{ #category : 'testing' }
XLSXTableGrowth >> isInData: aCell [

	^ aCell sheet == sheet and: [ data includesRow: aCell row number column: aCell column ]
]

{ #category : 'moving' }
XLSXTableGrowth >> moveCells [

	needsRoom ifTrue: [ super moveCells ]
]

{ #category : 'places' }
XLSXTableGrowth >> placesFrom: aNumber to: anotherNumber [

	^ needsRoom
		  ifTrue: [ super placesFrom: aNumber to: anotherNumber ]
		  ifFalse: [
				  {
					  aNumber.
					  anotherNumber } ]
]

{ #category : 'testing' }
XLSXTableGrowth >> pushesOut: aNumber [

	^ needsRoom and: [ super pushesOut: aNumber ]
]

{ #category : 'formulas' }
XLSXTableGrowth >> reference: aReference in: aSheet [
	"Without dollar signs, the reference may mean other rows for each cell that uses it."

	^ ((self grows: aReference in: aSheet) and: [ aReference corners allSatisfy: [ :each | axis isFixedIn: each ] ])
		  ifTrue: [ self grownReference: aReference ]
		  ifFalse: [ super reference: aReference in: aSheet ]
]

{ #category : 'accessing' }
XLSXTableGrowth >> refusal [

	^ 'The table {1} did not get new rows' format: { table name printString }
]

{ #category : 'places' }
XLSXTableGrowth >> ruleAreasIn: aString [
	"A rule for the only row of a table is for the new ones too."

	^ self areasIn: aString collect: [ :each |
			  (self covers: each)
				  ifTrue: [ self grown: each ]
				  ifFalse: [ self area: each ] ]
]

{ #category : 'initialization' }
XLSXTableGrowth >> setTable: aTable needsRoom: aBoolean [
	"The table still says its old places here. It says the new ones before the cells move."

	table := aTable.
	data := table dataArea.
	headerRow := table area firstRow.
	needsRoom := aBoolean
]

{ #category : 'testing' }
XLSXTableGrowth >> splits: anArea [

	^ needsRoom and: [ super splits: anArea ]
]

{ #category : 'formulas' }
XLSXTableGrowth >> word: aToken ofCell: aCell [

	^ (self isInData: aCell)
		  ifTrue: [ super word: aToken ofCell: aCell ]
		  ifFalse: [ self wordOutsideData: aToken in: aCell sheet ]
]

{ #category : 'formulas' }
XLSXTableGrowth >> wordOutsideData: aToken in: aSheet [

	^ (self grows: aToken in: aSheet)
		  ifTrue: [ self grownReference: aToken ]
		  ifFalse: [ aToken shiftedBy: self in: aSheet ]
]
