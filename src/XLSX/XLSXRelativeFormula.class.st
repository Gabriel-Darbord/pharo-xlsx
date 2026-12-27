"
I am one formula that a rule gives to all the cells of some areas, as a conditional format does. The formula is written for the first of these cells. The others read it as if it was copied to them.

	(XLSXRelativeFormula text: 'A2>A1' sheet: sheet areas: areas) shiftedBy: shift	""the new text, or nil when no single text is right for all cells""

The formula of a column of a table is written for the first row of data. This may be a new row, which was in none of the areas: shiftedBy:to: takes the area as it is afterwards.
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
XLSXRelativeFormula >> firstKeptOf: anArea [
	"The number of the first row or column that stays, or nil when the whole area is lost."

	| first last |
	first := shift axis firstOf: anArea.
	last := shift axis lastOf: anArea.
	^ {
		  first.
		  (shift last + 1) } detect: [ :each | (each between: first and: last) and: [ (self placeOf: each) isNotNil ] ] ifNone: [ nil ]
]

{ #category : 'accessing' }
XLSXRelativeFormula >> firstNumber [
	"The row or the column of the cell that the formula is written for."

	^ self firstNumberAlong: shift axis of: areas
]

{ #category : 'private' }
XLSXRelativeFormula >> firstNumberAlong: anAxis of: someAreas [

	^ (someAreas collect: [ :each | anAxis firstOf: each ]) min
]

{ #category : 'testing' }
XLSXRelativeFormula >> isSameForAllCells: aReference [
	"The way from a cell to the cells that it uses must change in the same way for all. It is enough to look at the rows or the columns around those where something changes."

	| ways |
	ways := Set new.
	(self numbersToTryFor: aReference) do: [ :number |
			(self placeOf: number) ifNotNil: [ :place |
					(self targetsOf: aReference from: number) ifNotNil: [ :old |
							| new |
							new := (shift moves: aReference in: sheet)
								       ifTrue: [ (shift placesFrom: old min to: old max) ifNil: [ ^ false ] ]
								       ifFalse: [ old asArray sorted ].
							old first > old last ifTrue: [ new := new reversed ].
							ways add: (aReference corners with: new collect: [ :corner :each |
										 (shift axis isFixedIn: corner)
											 ifTrue: [ each ]
											 ifFalse: [ each - place ] ]) ] ] ].
	^ ways size <= 1
]

{ #category : 'private' }
XLSXRelativeFormula >> numbersToTryFor: aReference [

	| axis numbers |
	axis := shift axis.
	numbers := Set new.
	{
		(shift first - 1).
		shift first.
		shift last.
		(shift last + 1) } do: [ :number |
			numbers add: number.
			aReference corners do: [ :each | numbers add: number - ((axis numberOf: each) - self firstNumber) ] ].
	numbers := numbers select: [ :number |
		           areas anySatisfy: [ :each | number between: (axis firstOf: each) and: (axis lastOf: each) ] ].
	areas do: [ :each |
			numbers
				add: (axis firstOf: each);
				add: (axis lastOf: each) ].
	^ numbers
]

{ #category : 'private' }
XLSXRelativeFormula >> placeOf: aNumber [

	^ (shift movesCellsOf: sheet)
		  ifTrue: [ shift placeOf: aNumber ]
		  ifFalse: [ aNumber ]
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

	| axis kept along across |
	shift := aShift.
	axis := shift axis.
	(areas isEmpty or: [ shift movesCells not ]) ifTrue: [ ^ shift textOf: tokens in: sheet ].
	tokens
		select: [ :each | each isReference and: [ axis isRelative: each ] ]
		thenDo: [ :each | (self isSameForAllCells: each) ifFalse: [ ^ nil ] ].
	kept := areas select: [ :each | (self firstKeptOf: each) isNotNil ].
	along := (kept collect: [ :each | self firstKeptOf: each ]) min - self firstNumber.
	across := (self firstNumberAlong: axis across of: kept) - (self firstNumberAlong: axis across of: areas).
	(along = 0 and: [ across = 0 ]) ifFalse: [
		tokens := tokens collect: [ :each | axis across copy: (axis copy: each by: along) by: across ] ].
	^ shift textOf: tokens in: sheet
]

{ #category : 'moving' }
XLSXRelativeFormula >> shiftedBy: aShift to: anArea [
	"The text for the first cell of the area, which is where the cells are afterwards. A new cell may be the first one there. Answer nil when no text is right, or when it would use a cell outside the sheet."

	| text axis distance words |
	text := (self shiftedBy: aShift) ifNil: [ ^ nil ].
	axis := shift axis.
	distance := (axis firstOf: anArea) - (self placeOf: (self firstKeptOf: areas first)).
	distance = 0 ifTrue: [ ^ text ].
	words := XLSXFormulaScanner tokensOf: text.
	words select: [ :each | each isReference and: [ axis isRelative: each ] ] thenDo: [ :each |
			each corners do: [ :corner |
				((axis isFixedIn: corner) or: [ (axis numberOf: corner) + distance between: 1 and: axis maximum ]) ifFalse: [ ^ nil ] ] ].
	^ XLSXFormulaScanner textOf: (words collect: [ :each | axis copy: each by: distance ])
]

{ #category : 'private' }
XLSXRelativeFormula >> targetsOf: aReference from: aNumber [
	"The rows or the columns that the reference means for a cell with this number, or nil when they would leave the sheet."

	| axis numbers |
	axis := shift axis.
	numbers := aReference corners collect: [ :each |
			           (axis isFixedIn: each)
				           ifTrue: [ axis numberOf: each ]
				           ifFalse: [ (axis numberOf: each) + aNumber - self firstNumber ] ].
	^ (numbers allSatisfy: [ :each | each between: 1 and: axis maximum ]) ifTrue: [ numbers ]
]
