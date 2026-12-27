"
I am a change of the places of the cells of a sheet, along its rows or its columns. I say where a row, a column, an area or a reference of a formula goes. I change nothing myself: see XLSXShiftPlan.

	shift := XLSXInsertion sheet: sheet axis: XLSXAxis rows first: 5 count: 2.
	shift placeOf: 6.	""8""
	shift area: (XLSXArea from: 'A1:B9')	""A1:B11""
"
Class {
	#name : 'XLSXShift',
	#superclass : 'Object',
	#instVars : [
		'sheet',
		'first',
		'count',
		'axis'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'testing' }
XLSXShift class >> isAbstract [

	^ self == XLSXShift
]

{ #category : 'instance creation' }
XLSXShift class >> sheet: aSheet axis: anAxis first: aNumber count: anInteger [
	"The first of the rows or columns that come or go, and how many they are."

	^ self new
		  setSheet: aSheet
		  axis: anAxis
		  first: aNumber
		  count: anInteger
]

{ #category : 'results' }
XLSXShift >> applyAfter: aWorkbook [
	"Tell the workbook which results may change, now that its cells are at their new places."

	self subclassResponsibility
]

{ #category : 'results' }
XLSXShift >> applyBefore: aWorkbook [
	"Tell the workbook which results may change, while its cells are still at their old places."

	self subclassResponsibility
]

{ #category : 'places' }
XLSXShift >> area: anArea [
	"Where the area goes, or nil when nothing stays of it."

	^ (self placesFrom: (axis firstOf: anArea) to: (axis lastOf: anArea)) ifNotNil: [ :places |
		  axis area: anArea from: places first to: places second ]
]

{ #category : 'places' }
XLSXShift >> areasIn: aString [
	"Where the areas of a list with spaces go, such as 'A1:B2 D4'. The answer is empty when nothing stays. What is no area stays as it is."

	^ self areasIn: aString collect: [ :each | self area: each ]
]

{ #category : 'places' }
XLSXShift >> areasIn: aString collect: aBlock [
	"The list with the areas that the block gives, without those where it gives nil."

	| kept |
	kept := OrderedCollection new.
	aString substrings do: [ :each |
			(XLSXArea from: each ifInvalid: [ nil ]) ifNil: [ kept add: each ] ifNotNil: [ :area |
					(aBlock value: area) ifNotNil: [ :moved |
							kept add: (moved = area
									 ifTrue: [ each ]
									 ifFalse: [ moved asString ]) ] ] ].
	^ ' ' join: kept
]

{ #category : 'accessing' }
XLSXShift >> axis [

	^ axis
]

{ #category : 'places' }
XLSXShift >> changedArea [
	"The rows or the columns that I add or take away."

	^ axis stripeFrom: first to: (self last min: axis maximum)
]

{ #category : 'accessing' }
XLSXShift >> count [
	^ count
]

{ #category : 'testing' }
XLSXShift >> dependsOnItsUser: aReference [
	"Whether the reference is to cells that move, and to other ones for each cell that uses its name. Such a name cannot follow, because it has one text for all."

	^ (axis isRelative: aReference) and: [ self moves: aReference in: nil ]
]

{ #category : 'accessing' }
XLSXShift >> first [
	^ first
]

{ #category : 'formulas' }
XLSXShift >> formula: aString in: aSheet [
	"The text of the formula afterwards, or nil when it uses cells that are lost."

	^ self textOf: (XLSXFormulaScanner tokensOf: aString) in: aSheet
]

{ #category : 'formulas' }
XLSXShift >> formula: aString ofTotalsIn: aSheet [
	"The formula of the totals of a table on this sheet. It is the one of a single cell, which is below the data."

	^ self formula: aString in: aSheet
]

{ #category : 'accessing' }
XLSXShift >> last [

	^ first + count - 1
]

{ #category : 'places' }
XLSXShift >> linkTo: aString [
	"Where the link to a place of the workbook goes, such as May!A1. As in Excel, a link still shows the same address when the cells move."

	^ aString
]

{ #category : 'moving' }
XLSXShift >> moveCells [
	"Give the cells their new places in memory. The formulas and the rest are already right."

	axis moveCellsOf: sheet by: self
]

{ #category : 'testing' }
XLSXShift >> moves: aReference in: aSheet [
	"Whether the reference, in a formula of this sheet, is to cells of mine. One such as !A1 is to the sheet where its name is used."

	| names ends sheets |
	aReference isExternal ifTrue: [ ^ false ].
	names := aReference sheetNames.
	names ifEmpty: [ ^ aSheet == sheet ].
	names size = 1 ifTrue: [ ^ names first isEmpty or: [ sheet isNamed: names first ] ].
	sheets := sheet workbook allSheets.
	ends := names collect: [ :each | sheets findFirst: [ :other | other isNamed: each ] ].
	^ (sheets indexOf: sheet) between: ends min and: ends max
]

{ #category : 'testing' }
XLSXShift >> movesCells [
	"Whether cells get another place, and not only another name."

	^ true
]

{ #category : 'testing' }
XLSXShift >> movesCellsOf: aSheet [

	^ self movesCells and: [ aSheet == sheet ]
]

{ #category : 'accessing' }
XLSXShift >> nameOfSheet: aString [
	"The name that the sheet with this name has afterwards."

	^ aString
]

{ #category : 'places' }
XLSXShift >> pivotTableNamed: aString [
	"The name that a chart gives to its pivot table. It has the name of the sheet in it."

	^ aString
]

{ #category : 'places' }
XLSXShift >> placeOf: aNumber [
	"The number that the row or the column has afterwards, or nil when it is lost."

	^ (self placesFrom: aNumber to: aNumber) ifNotNil: [ :places | places first ]
]

{ #category : 'places' }
XLSXShift >> placeOfCell: aReference [
	"The address that the cell has afterwards, or nil when it is lost."

	^ (self placeOf: (axis numberOf: aReference)) ifNotNil: [ :place | axis move: aReference to: place ]
]

{ #category : 'places' }
XLSXShift >> placesFrom: aNumber to: anotherNumber [
	"The first and the last of these rows or columns afterwards, or nil when nothing stays of them. What goes to the end of the sheet, such as a whole column when rows move, still does."

	self subclassResponsibility
]

{ #category : 'planning' }
XLSXShift >> planColumnsOf: aTableShift [
	"Give the new columns of a table their names."

	
]

{ #category : 'printing' }
XLSXShift >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: first;
		nextPut: $:;
		print: self last;
		nextPut: $)
]

{ #category : 'testing' }
XLSXShift >> pushesOut: aNumber [
	"Whether the row or the column would leave the sheet, and not because it is taken away."

	^ false
]

{ #category : 'formulas' }
XLSXShift >> reference: aReference in: aSheet [
	"The reference as a formula of the sheet has to write it afterwards, or nil when I cannot tell: its cells are lost, or they are on several sheets and only one of them changes."

	| numbers moved |
	(self moves: aReference in: aSheet) ifFalse: [ ^ aReference ].
	numbers := aReference corners collect: [ :each | axis numberOf: each ].
	numbers first ifNil: [ ^ aReference ].
	moved := (self placesFrom: numbers min to: numbers max) ifNil: [ ^ nil ].
	numbers first > numbers second ifTrue: [ moved := moved reversed ].
	moved = numbers ifTrue: [ ^ aReference ].
	(aReference sheetNames size > 1 or: [ aReference sheetNames includes: '' ]) ifTrue: [ ^ nil ].
	^ aReference
		  withFirst: (axis corner: aReference first at: moved first)
		  last: (aReference last ifNotNil: [ :corner | axis corner: corner at: moved second ])
]

{ #category : 'accessing' }
XLSXShift >> refusal [
	"The start of the message when the change is refused."

	^ self subclassResponsibility
]

{ #category : 'formulas' }
XLSXShift >> refuseFormula: aString of: aPlace in: aPlan [
	"The formula has no right text afterwards. Say why."

	aPlan refuse: ('the formula {1} of {2} cannot follow, because cells that it uses are lost or do not move together' format: {
				 aString.
				 aPlace })
]

{ #category : 'places' }
XLSXShift >> ruleAreasIn: aString [
	"The same for the cells of a conditional format or a data validation."

	^ self areasIn: aString
]

{ #category : 'initialization' }
XLSXShift >> setSheet: aSheet axis: anAxis first: aNumber count: anInteger [

	sheet := aSheet.
	axis := anAxis.
	first := aNumber.
	count := anInteger
]

{ #category : 'accessing' }
XLSXShift >> sheet [
	^ sheet
]

{ #category : 'testing' }
XLSXShift >> splits: anArea [
	"Whether the area would grow, or lose some of its rows and not all."

	self subclassResponsibility
]

{ #category : 'formulas' }
XLSXShift >> textOf: tokens in: aSheet [

	^ self textOf: tokens with: [ :each | each shiftedBy: self in: aSheet ]
]

{ #category : 'formulas' }
XLSXShift >> textOf: tokens ofCell: aCell [
	"The text of the formula of the cell afterwards, or nil when it uses cells that are lost."

	^ self textOf: tokens with: [ :each | self word: each ofCell: aCell ]
]

{ #category : 'formulas' }
XLSXShift >> textOf: tokens with: aBlock [

	^ String streamContents: [ :stream | tokens do: [ :each | stream nextPutAll: ((aBlock value: each) ifNil: [ ^ nil ]) text ] ]
]

{ #category : 'formulas' }
XLSXShift >> word: aToken in: aSheet [
	"A word of a formula that is no reference, such as a name or a table. The cells of a table move, but not its name."

	^ aToken
]

{ #category : 'formulas' }
XLSXShift >> word: aToken ofCell: aCell [
	"The word as the formula of the cell needs it afterwards."

	^ aToken shiftedBy: self in: aCell sheet
]
