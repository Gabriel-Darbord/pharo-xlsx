"
I am one formula that a rule gives to all the cells of some areas, as a conditional format does. The formula is written for the first of these cells. The others read it as if it was copied to them.

	(XLSXRelativeFormula text: 'A2>A1' sheet: sheet areas: areas) shiftedBy: shift	""the new text, or nil when no single text is right for all cells""
"
Class {
	#name : 'XLSXRelativeFormula',
	#superclass : 'Object',
	#instVars : [
		'tokens',
		'sheet',
		'areas',
		'shift'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'instance creation' }
XLSXRelativeFormula class >> text: aString sheet: aSheet areas: areas [

	^ self new setTokens: (XLSXFormulaScanner tokensOf: aString) sheet: aSheet areas: areas
]

{ #category : 'private' }
XLSXRelativeFormula >> firstColumnOf: someAreas [

	^ (someAreas collect: [ :each | each firstColumn ]) min
]

{ #category : 'private' }
XLSXRelativeFormula >> firstKeptRowOf: anArea [
	"Or nil when the whole area is lost."

	^ {
		  anArea firstRow.
		  (shift last + 1) }
		  detect: [ :each | (each between: anArea firstRow and: anArea lastRow) and: [ (self placeOf: each) isNotNil ] ]
		  ifNone: [ nil ]
]

{ #category : 'private' }
XLSXRelativeFormula >> firstRow [

	^ (areas collect: [ :each | each firstRow ]) min
]

{ #category : 'private' }
XLSXRelativeFormula >> isSameForAllCells: aReference [
	"The way from a cell to the cells that it uses must change in the same way for all. It is enough to look at the rows around those where something changes."

	| ways |
	ways := Set new.
	(self rowsToTryFor: aReference) do: [ :row |
			(self placeOf: row) ifNotNil: [ :place |
					(self targetRowsOf: aReference from: row) ifNotNil: [ :old |
							| new |
							new := (shift moves: aReference in: sheet)
								       ifTrue: [ (shift rowsFrom: old min to: old max) ifNil: [ ^ false ] ]
								       ifFalse: [ old asArray sorted ].
							old first > old last ifTrue: [ new := new reversed ].
							ways add: (aReference corners with: new collect: [ :corner :each |
										 corner rowIsFixed
											 ifTrue: [ each ]
											 ifFalse: [ each - place ] ]) ] ] ].
	^ ways size <= 1
]

{ #category : 'private' }
XLSXRelativeFormula >> placeOf: aRow [

	^ sheet == shift sheet
		  ifTrue: [ shift row: aRow ]
		  ifFalse: [ aRow ]
]

{ #category : 'private' }
XLSXRelativeFormula >> rowsToTryFor: aReference [

	| rows |
	rows := Set new.
	{
		(shift first - 1).
		shift first.
		shift last.
		(shift last + 1) } do: [ :row |
			rows add: row.
			aReference corners do: [ :each | rows add: row - (each row - self firstRow) ] ].
	rows := rows select: [ :row | areas anySatisfy: [ :each | row between: each firstRow and: each lastRow ] ].
	areas do: [ :each |
			rows
				add: each firstRow;
				add: each lastRow ].
	^ rows
]

{ #category : 'initialization' }
XLSXRelativeFormula >> setTokens: aCollection sheet: aSheet areas: anotherCollection [

	tokens := aCollection.
	sheet := aSheet.
	areas := anotherCollection
]

{ #category : 'moving' }
XLSXRelativeFormula >> shiftedBy: aShift [
	"The text for the first cell that stays. Answer nil when the cells would need different texts, or when one of them uses a cell that is lost."

	| kept rows columns |
	shift := aShift.
	areas ifEmpty: [ ^ shift textOf: tokens in: sheet ].
	tokens
		select: [ :each | each isReference and: [ each hasRelativeRow ] ]
		thenDo: [ :each | (self isSameForAllCells: each) ifFalse: [ ^ nil ] ].
	kept := areas select: [ :each | (self firstKeptRowOf: each) isNotNil ].
	rows := (kept collect: [ :each | self firstKeptRowOf: each ]) min - self firstRow.
	columns := (self firstColumnOf: kept) - (self firstColumnOf: areas).
	(rows = 0 and: [ columns = 0 ]) ifFalse: [ tokens := tokens collect: [ :each | each movedByRows: rows columns: columns ] ].
	^ shift textOf: tokens in: sheet
]

{ #category : 'private' }
XLSXRelativeFormula >> targetRowsOf: aReference from: aRow [
	"The rows that the reference means for a cell of this row, or nil when they would leave the sheet."

	| rows |
	rows := aReference corners collect: [ :each |
			        each rowIsFixed
				        ifTrue: [ each row ]
				        ifFalse: [ each row + aRow - self firstRow ] ].
	^ (rows allSatisfy: [ :each | each between: 1 and: XLSXReference maximumRow ]) ifTrue: [ rows ]
]
