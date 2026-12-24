"
I am a change of the numbers of the rows of a sheet. I say where a row, an area or a reference of a formula goes. I change nothing myself: see XLSXShiftPlan.

	shift := XLSXRowInsertion sheet: sheet first: 5 count: 2.
	shift area: (XLSXArea from: 'A1:B9')	""A1:B11""
"
Class {
	#name : 'XLSXShift',
	#superclass : 'Object',
	#instVars : [
		'sheet',
		'first',
		'count'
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
XLSXShift class >> sheet: aSheet first: aRow count: anInteger [

	^ self new setSheet: aSheet first: aRow count: anInteger
]

{ #category : 'editing' }
XLSXShift >> applyAfter: aWorkbook [
	"Tell the workbook which results may change, now that its cells are at their new places."

	self subclassResponsibility
]

{ #category : 'editing' }
XLSXShift >> applyBefore: aWorkbook [
	"Tell the workbook which results may change, while its cells are still at their old places."

	self subclassResponsibility
]

{ #category : 'moving' }
XLSXShift >> area: anArea [
	"Where the area goes, or nil when nothing stays of it."

	^ (self rowsFrom: anArea firstRow to: anArea lastRow) ifNotNil: [ :rows | anArea withRowsFrom: rows first to: rows second ]
]

{ #category : 'moving' }
XLSXShift >> areasIn: aString [
	"Where the areas of a list with spaces go, such as 'A1:B2 D4'. The answer is empty when nothing stays. What is no area stays as it is."

	| kept |
	kept := OrderedCollection new.
	aString substrings do: [ :each |
			(XLSXArea from: each ifInvalid: [ nil ]) ifNil: [ kept add: each ] ifNotNil: [ :area |
					(self area: area) ifNotNil: [ :moved |
							kept add: (moved = area
									 ifTrue: [ each ]
									 ifFalse: [ moved asString ]) ] ] ].
	^ ' ' join: kept
]

{ #category : 'accessing' }
XLSXShift >> count [
	^ count
]

{ #category : 'accessing' }
XLSXShift >> first [
	^ first
]

{ #category : 'moving' }
XLSXShift >> formula: aString in: aSheet [
	"The text of the formula afterwards, or nil when it uses cells that are lost."

	^ self textOf: (XLSXFormulaScanner tokensOf: aString) in: aSheet
]

{ #category : 'accessing' }
XLSXShift >> last [

	^ first + count - 1
]

{ #category : 'testing' }
XLSXShift >> moves: aReference in: aSheet [
	"Whether the reference, in a formula of this sheet, is to cells of mine."

	| names ends sheets |
	aReference isExternal ifTrue: [ ^ false ].
	names := aReference sheetNames.
	names ifEmpty: [ ^ aSheet == sheet ].
	names size = 1 ifTrue: [ ^ names first sameAs: sheet name ].
	sheets := sheet workbook allSheets.
	ends := names collect: [ :each | sheets findFirst: [ :other | other name sameAs: each ] ].
	^ (sheets indexOf: sheet) between: ends min and: ends max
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

{ #category : 'moving' }
XLSXShift >> reference: aReference in: aSheet [
	"The reference as a formula of the sheet has to write it afterwards, or nil when I cannot tell: its cells are lost, or they are on several sheets and only one of them changes."

	| corners rows moved |
	(self moves: aReference in: aSheet) ifFalse: [ ^ aReference ].
	aReference first row ifNil: [ ^ aReference ].
	corners := {
		           aReference first.
		           (aReference last ifNil: [ aReference first ]) }.
	rows := corners collect: [ :each | each row ].
	moved := (self rowsFrom: rows min to: rows max) ifNil: [ ^ nil ].
	rows first > rows second ifTrue: [ moved := moved reversed ].
	moved = rows ifTrue: [ ^ aReference ].
	aReference sheetNames size > 1 ifTrue: [ ^ nil ].
	^ aReference
		  withFirst: (aReference first withRow: moved first)
		  last: (aReference last ifNotNil: [ :corner | corner withRow: moved second ])
]

{ #category : 'errors' }
XLSXShift >> refusal [
	"The start of the message when the change is refused."

	^ self subclassResponsibility
]

{ #category : 'moving' }
XLSXShift >> row: aRow [
	"The number that the row has afterwards, or nil when it is lost."

	^ (self rowsFrom: aRow to: aRow) ifNotNil: [ :rows | rows first ]
]

{ #category : 'accessing' }
XLSXShift >> rows [
	"The rows that I add or take away, as an area."

	^ XLSXArea
		  firstRow: first
		  column: 1
		  lastRow: self last
		  column: XLSXReference maximumColumn
]

{ #category : 'moving' }
XLSXShift >> rowsFrom: top to: bottom [
	"The first and the last of these rows afterwards, or nil when nothing stays of them. What goes down to the end of the sheet, such as a whole column, still does."

	self subclassResponsibility
]

{ #category : 'initialization' }
XLSXShift >> setSheet: aSheet first: aRow count: anInteger [

	sheet := aSheet.
	first := aRow.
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

{ #category : 'moving' }
XLSXShift >> textOf: tokens in: aSheet [

	^ String streamContents: [ :stream |
		  tokens do: [ :each | stream nextPutAll: ((each shiftedBy: self in: aSheet) ifNil: [ ^ nil ]) text ] ]
]

{ #category : 'moving' }
XLSXShift >> word: aToken in: aSheet [
	"A word of a formula that is no reference, such as a name or a table. The rows of a table move, but not its name."

	^ aToken
]
