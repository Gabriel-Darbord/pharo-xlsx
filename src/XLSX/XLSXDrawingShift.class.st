"
I plan the new places of the pictures, charts, shapes and comments that lie over the cells. A drawing moves and grows with its cells as the file says. A drawing whose rows or columns are all removed keeps its size and goes to the place of what comes after them.

	(XLSXDrawingShift plan: plan document: part document) planDrawing
"
Class {
	#name : 'XLSXDrawingShift',
	#superclass : 'Object',
	#instVars : [
		'plan',
		'shift',
		'document',
		'axis'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'instance creation' }
XLSXDrawingShift class >> plan: aPlan document: aDocument [

	^ self new setPlan: aPlan document: aDocument
]

{ #category : 'planning' }
XLSXDrawingShift >> clearOffsetOf: anElement [

	(anElement elementNamed: axis drawingOffsetName) ifNotNil: [ :offset | plan setText: '0' of: offset in: document ]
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

{ #category : 'testing' }
XLSXDrawingShift >> isLost: anElement [
	"Whether the data is the one of a comment whose cell is lost."

	^ (anElement attributeAt: #ObjectType) = 'Note' and: [
		  (anElement elementNamed: axis oldNumberName) isNotNil and: [ (shift placeOf: (self oldNumberOf: anElement)) isNil ] ]
]

{ #category : 'testing' }
XLSXDrawingShift >> losesItsEnd: ends [
	"Whether the row or the column where the drawing ends goes, and others stay under it."

	^ (shift placeOf: ends second) isNil and: [ (shift placesFrom: ends first to: ends second) isNotNil ]
]

{ #category : 'private' }
XLSXDrawingShift >> move: numbers by: aNumber [
	"The drawing stays in the sheet, even when it is larger than what is left there."

	| distance |
	distance := aNumber min: axis maximum - 1 - (numbers at: axis oldAnchorIndexes last).
	axis oldAnchorIndexes do: [ :each | numbers at: each put: ((numbers at: each) + distance max: 0) ]
]

{ #category : 'accessing' }
XLSXDrawingShift >> numberOf: anElement [
	"The row or the column from 1."

	| number |
	number := anElement elementNamed: axis drawingNumberName.
	^ (number ifNil: [ 0 ] ifNotNil: [ number text trimBoth asInteger ifNil: [ 0 ] ]) + 1
]

{ #category : 'accessing' }
XLSXDrawingShift >> offsetOf: anElement [

	^ (anElement elementNamed: axis drawingOffsetName)
		  ifNil: [ 0 ]
		  ifNotNil: [ :offset | offset text trimBoth asInteger ifNil: [ 0 ] ]
]

{ #category : 'accessing' }
XLSXDrawingShift >> oldNumberOf: anElement [

	^ ((anElement elementNamed: axis oldNumberName) text trimBoth asInteger ifNil: [ 0 ]) + 1
]

{ #category : 'private' }
XLSXDrawingShift >> placesOf: ends endingInside: aBoolean [
	"A drawing that ends at the start of a row or a column covers only what is before it."

	| last moved |
	last := aBoolean
		        ifTrue: [ ends second ]
		        ifFalse: [ ends second - 1 max: ends first ].
	moved := (shift placesFrom: ends first to: last) ifNil: [ ^ self placesWithSameSize: ends ].
	^ {
		  moved first.
		  (moved second + ends second - last + (aBoolean & (shift placeOf: last) isNil
			    ifTrue: [ 1 ]
			    ifFalse: [ 0 ])) }
]

{ #category : 'private' }
XLSXDrawingShift >> placesWithSameSize: ends [
	"What is lost gives its place to what comes after."

	| start |
	start := (shift placeOf: ends first) ifNil: [ shift first ].
	^ {
		  start.
		  (start + ends second - ends first) }
]

{ #category : 'planning' }
XLSXDrawingShift >> planAnchor: anElement [
	"The rows and the columns of an anchor count from 0, and its offsets go from their start."

	| from to ends new isFixed |
	(self isFixed: anElement) ifTrue: [ ^ self ].
	from := anElement elementNamed: #from.
	from ifNil: [ ^ self ].
	to := anElement elementNamed: #to.
	ends := {
		        (self numberOf: from).
		        (self numberOf: (to ifNil: [ from ])) }.
	isFixed := to isNil or: [ self hasFixedSize: anElement ].
	new := isFixed
		       ifTrue: [ self placesWithSameSize: ends ]
		       ifFalse: [ self placesOf: ends endingInside: (self offsetOf: to) > 0 ].
	self setNumber: new first of: from.
	(shift placeOf: ends first) ifNil: [ self clearOffsetOf: from ].
	to ifNil: [ ^ self ].
	self setNumber: new second of: to.
	(isFixed not and: [ self losesItsEnd: ends ]) ifTrue: [ self clearOffsetOf: to ]
]

{ #category : 'planning' }
XLSXDrawingShift >> planDrawing [

	document root withAllElementsDo: [ :each |
		(#( twoCellAnchor oneCellAnchor ) includes: each name) ifTrue: [ self planAnchor: each ] ]
]

{ #category : 'planning' }
XLSXDrawingShift >> planOldAnchorOf: anElement [
	"The anchor lists the column, its offset, the row and its offset, for the start and for the end. A comment goes with its cell."

	| number anchor numbers start distance |
	anchor := anElement elementNamed: #Anchor.
	numbers := anchor ifNil: [ #(  ) ] ifNotNil: [ (anchor text splitOn: $,) collect: [ :each | each trimBoth asInteger ] ].
	(numbers size = 8 and: [ (numbers includes: nil) not ]) ifFalse: [ numbers := nil ].
	number := anElement elementNamed: axis oldNumberName.
	start := number
		         ifNil: [ numbers ifNil: [ ^ self ] ifNotNil: [ (numbers at: axis oldAnchorIndexes first) + 1 ] ]
		         ifNotNil: [ self oldNumberOf: anElement ].
	distance := ((shift placeOf: start) ifNil: [ shift first ]) - start.
	distance = 0 ifTrue: [ ^ self ].
	number ifNotNil: [ plan setText: (start + distance - 1) printString of: number in: document ].
	numbers ifNil: [ ^ self ].
	self move: numbers by: distance.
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
								self planOldFormulasIn: data of: shift sheet ] ] ]
]

{ #category : 'planning' }
XLSXDrawingShift >> planOldFormulasIn: anElement of: aSheet [
	"A control names no sheet when it uses cells of its own one."

	anElement withAllElementsDo: [ :each |
			(#( FmlaLink FmlaRange FmlaGroup FmlaTxbx FmlaPict FmlaMacro ) includes: each name) ifTrue: [
					plan
						planFormula: each
						of: 'a control'
						sheet: aSheet
						in: document ] ]
]

{ #category : 'planning' }
XLSXDrawingShift >> setNumber: aNumber of: anElement [

	| element |
	aNumber > axis maximum ifTrue: [ plan refuse: 'a drawing would leave the sheet' ].
	element := anElement elementNamed: axis drawingNumberName.
	(element isNil or: [ aNumber = (self numberOf: anElement) ]) ifTrue: [ ^ self ].
	plan setText: (aNumber - 1) printString of: element in: document
]

{ #category : 'initialization' }
XLSXDrawingShift >> setPlan: aPlan document: aDocument [

	plan := aPlan.
	shift := plan shift.
	axis := shift axis.
	document := aDocument
]
