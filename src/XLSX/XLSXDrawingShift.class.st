"
I plan the new places of the pictures, charts, shapes and comments that lie over the cells. A drawing moves and grows with its cells as the file says. A drawing whose rows are all removed keeps its size and goes to the row that comes in their place.
"
Class {
	#name : 'XLSXDrawingShift',
	#superclass : 'Object',
	#instVars : [
		'plan',
		'shift',
		'document'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'instance creation' }
XLSXDrawingShift class >> plan: aPlan document: aDocument [

	^ self new setPlan: aPlan document: aDocument
]

{ #category : 'private' }
XLSXDrawingShift >> clearOffsetOf: anElement [

	(anElement elementNamed: #rowOff) ifNotNil: [ :offset | plan setText: '0' of: offset in: document ]
]

{ #category : 'private' }
XLSXDrawingShift >> hasFixedSize: anElement [

	anElement name == #anchor ifTrue: [ ^ (anElement booleanAt: #sizeWithCells) not ].
	^ (anElement attributeAt: #editAs) = 'oneCell'
]

{ #category : 'private' }
XLSXDrawingShift >> isFixed: anElement [
	"Whether the drawing stays at its place on the page when the cells move."

	anElement name == #anchor ifTrue: [ ^ (anElement booleanAt: #moveWithCells) not ].
	^ (anElement attributeAt: #editAs) = 'absolute'
]

{ #category : 'private' }
XLSXDrawingShift >> isLost: anElement [
	"Whether the data is the one of a comment whose cell is lost."

	^ (anElement attributeAt: #ObjectType) = 'Note' and: [
		  (anElement elementNamed: #Row) isNotNil and: [ (shift row: (self oldRowOf: anElement)) isNil ] ]
]

{ #category : 'private' }
XLSXDrawingShift >> offsetOf: anElement [

	^ (anElement elementNamed: #rowOff) ifNil: [ 0 ] ifNotNil: [ :offset | offset text trimBoth asInteger ifNil: [ 0 ] ]
]

{ #category : 'private' }
XLSXDrawingShift >> oldRowOf: anElement [

	^ ((anElement elementNamed: #Row) text trimBoth asInteger ifNil: [ 0 ]) + 1
]

{ #category : 'planning' }
XLSXDrawingShift >> planAnchor: anElement [
	"The rows of an anchor count from 0, and its offsets go down from the top of the row."

	| from to rows new |
	(self isFixed: anElement) ifTrue: [ ^ self ].
	from := anElement elementNamed: #from.
	from ifNil: [ ^ self ].
	to := anElement elementNamed: #to.
	rows := {
		        (self rowOf: from).
		        (self rowOf: (to ifNil: [ from ])) }.
	new := (to isNil or: [ self hasFixedSize: anElement ])
		       ifTrue: [ self rowsWithSameSize: rows ]
		       ifFalse: [ self rows: rows endingInside: (self offsetOf: to) > 0 ].
	self setRow: new first of: from.
	(shift row: rows first) ifNil: [ self clearOffsetOf: from ].
	to ifNil: [ ^ self ].
	self setRow: new second of: to.
	(new second - new first < (rows second - rows first) and: [ (shift row: rows second) isNil ]) ifTrue: [ self clearOffsetOf: to ]
]

{ #category : 'planning' }
XLSXDrawingShift >> planDrawing [

	document root withAllElementsDo: [ :each |
		(#( twoCellAnchor oneCellAnchor ) includes: each name) ifTrue: [ self planAnchor: each ] ]
]

{ #category : 'planning' }
XLSXDrawingShift >> planOldAnchorOf: anElement [
	"The anchor lists the column, its offset, the row and its offset, for the start and for the end. A comment goes with its cell."

	| row anchor numbers start distance |
	anchor := anElement elementNamed: #Anchor.
	numbers := anchor ifNil: [ #(  ) ] ifNotNil: [ (anchor text splitOn: $,) collect: [ :each | each trimBoth asInteger ] ].
	(numbers size = 8 and: [ (numbers includes: nil) not ]) ifFalse: [ numbers := nil ].
	row := anElement elementNamed: #Row.
	start := row ifNil: [ numbers ifNil: [ ^ self ] ifNotNil: [ (numbers at: 3) + 1 ] ] ifNotNil: [ self oldRowOf: anElement ].
	distance := ((shift row: start) ifNil: [ shift first ]) - start.
	distance = 0 ifTrue: [ ^ self ].
	row ifNotNil: [ plan setText: (start + distance - 1) printString of: row in: document ].
	numbers ifNil: [ ^ self ].
	numbers
		at: 3 put: ((numbers at: 3) + distance max: 0);
		at: 7 put: ((numbers at: 7) + distance max: 0).
	plan setText: (', ' join: (numbers collect: [ :each | each printString ])) of: anchor in: document
]

{ #category : 'planning' }
XLSXDrawingShift >> planOldDrawing [
	"Excel still draws the comments and the controls of a sheet in this older language."

	document root withAllElementsDo: [ :shape |
			(shape elementNamed: #ClientData) ifNotNil: [ :data |
					(self isLost: data)
						ifTrue: [ plan edit: document with: [ document removeElement: shape ] ]
						ifFalse: [
								self planOldAnchorOf: data.
								self planOldFormulasIn: data ] ] ]
]

{ #category : 'planning' }
XLSXDrawingShift >> planOldFormulasIn: anElement [

	anElement withAllElementsDo: [ :each |
			(#( FmlaLink FmlaRange FmlaGroup FmlaTxbx FmlaPict FmlaMacro ) includes: each name) ifTrue: [
				plan planFormula: each of: 'a control' in: document ] ]
]

{ #category : 'private' }
XLSXDrawingShift >> rowOf: anElement [
	"The row from 1."

	| row |
	row := anElement elementNamed: #row.
	^ (row ifNil: [ 0 ] ifNotNil: [ row text trimBoth asInteger ifNil: [ 0 ] ]) + 1
]

{ #category : 'moving' }
XLSXDrawingShift >> rows: rows endingInside: aBoolean [
	"A drawing that ends at the top of a row covers only the rows before it."

	| last moved |
	last := aBoolean
		        ifTrue: [ rows second ]
		        ifFalse: [ rows second - 1 max: rows first ].
	moved := (shift rowsFrom: rows first to: last) ifNil: [ ^ self rowsWithSameSize: rows ].
	^ {
		  moved first.
		  (moved second + rows second - last + (aBoolean & (shift row: last) isNil
			    ifTrue: [ 1 ]
			    ifFalse: [ 0 ])) }
]

{ #category : 'moving' }
XLSXDrawingShift >> rowsWithSameSize: rows [
	"A lost row gives its place to the row that comes after."

	| start |
	start := (shift row: rows first) ifNil: [ shift first ].
	^ {
		  start.
		  (start + rows second - rows first) }
]

{ #category : 'initialization' }
XLSXDrawingShift >> setPlan: aPlan document: aDocument [

	plan := aPlan.
	shift := plan shift.
	document := aDocument
]

{ #category : 'private' }
XLSXDrawingShift >> setRow: aRow of: anElement [

	aRow > XLSXReference maximumRow ifTrue: [ plan refuse: 'a drawing would leave the sheet' ].
	(aRow = (self rowOf: anElement) or: [ (anElement elementNamed: #row) isNil ]) ifTrue: [ ^ self ].
	plan setText: (aRow - 1) printString of: (anElement elementNamed: #row) in: document
]
