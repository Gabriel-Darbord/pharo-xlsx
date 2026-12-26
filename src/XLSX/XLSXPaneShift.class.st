"
I plan how the rows or the columns that stay on the screen grow and shrink when cells move. When none is left in one direction, the panes of that direction go. Where the user was in the sheet does not change.

	(XLSXPaneShift plan: plan document: document view: element) run
"
Class {
	#name : 'XLSXPaneShift',
	#superclass : 'Object',
	#instVars : [
		'plan',
		'shift',
		'document',
		'view',
		'pane'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'instance creation' }
XLSXPaneShift class >> plan: aPlan document: aDocument view: anElement [

	^ self new setPlan: aPlan document: aDocument view: anElement
]

{ #category : 'testing' }
XLSXPaneShift >> isFrozen [
	"A pane that the user only divided counts in points, and does not stay."

	^ pane isNotNil and: [ #( 'frozen' 'frozenSplit' ) includes: (pane attributeAt: #state ifAbsent: [ 'split' ]) ]
]

{ #category : 'planning' }
XLSXPaneShift >> removeSelectionsIn: names [

	(view elementsNamed: #selection)
		select: [ :each | names includes: (each attributeAt: #pane ifAbsent: [ 'topLeft' ]) ]
		thenDo: [ :each | plan edit: document with: [ document removeElement: each ] ]
]

{ #category : 'planning' }
XLSXPaneShift >> run [
	"The frozen rows or columns start at the first one that the view shows."

	| count start places newStart newCount |
	self isFrozen ifFalse: [ ^ self ].
	count := self sizeAlong: shift axis.
	count = 0 ifTrue: [ ^ self ].
	start := self startOf: view ifAbsent: 1.
	places := shift placesFrom: start to: start + count - 1.
	newStart := (start = 1 or: [ places isNil ])
		            ifTrue: [ start min: shift first ]
		            ifFalse: [ places first ].
	newCount := places ifNil: [ 0 ] ifNotNil: [ places second - newStart + 1 ].
	self setStart: newStart of: view.
	newCount = 0 ifTrue: [ ^ self unfreeze ].
	plan
		set: shift axis splitName
		of: pane
		to: newCount
		in: document.
	self setStart: (self startAfter: start + count - 1 movedTo: newStart + newCount - 1) of: pane
]

{ #category : 'initialization' }
XLSXPaneShift >> setPlan: aPlan document: aDocument view: anElement [

	plan := aPlan.
	shift := plan shift.
	document := aDocument.
	view := anElement.
	pane := view elementNamed: #pane
]

{ #category : 'planning' }
XLSXPaneShift >> setStart: aNumber of: anElement [

	| area |
	area := XLSXArea from: (anElement attributeAt: #topLeftCell ifAbsent: [ '' ]) ifInvalid: [ ^ self ].
	plan
		set: #topLeftCell
		of: anElement
		to: (shift axis move: area first to: aNumber)
		in: document
]

{ #category : 'accessing' }
XLSXPaneShift >> sizeAlong: anAxis [

	^ (XLSXNumberParser numberFrom: (pane attributeAt: anAxis splitName ifAbsent: [ '0' ])) truncated
]

{ #category : 'accessing' }
XLSXPaneShift >> startAfter: last movedTo: newLast [
	"The pane that moves still starts with the same cells, unless it started right after the frozen ones."

	| start |
	start := self startOf: pane ifAbsent: last + 1.
	start <= (last + 1) ifTrue: [ ^ newLast + 1 ].
	^ ((shift placeOf: start) ifNil: [ shift first ]) max: newLast + 1
]

{ #category : 'accessing' }
XLSXPaneShift >> startOf: anElement ifAbsent: aNumber [
	"The first row or column that the view or its last pane shows."

	^ (XLSXArea from: (anElement attributeAt: #topLeftCell ifAbsent: [ '' ]) ifInvalid: [ ^ aNumber ]) in: [ :area |
		  shift axis firstOf: area ]
]

{ #category : 'planning' }
XLSXPaneShift >> unfreeze [

	| axis lost |
	axis := shift axis.
	(self sizeAlong: axis across) = 0 ifTrue: [
			self removeSelectionsIn: axis panesAfter , axis across panesAfter.
			^ plan edit: document with: [ document removeElement: pane ] ].
	lost := axis panesAfter.
	self removeSelectionsIn: lost.
	self setStart: 1 of: pane.
	plan edit: document with: [ document removeAttribute: axis splitName of: pane ].
	(pane attributeAt: #activePane) ifNotNil: [ :active |
			(lost includes: active) ifTrue: [
					plan
						set: #activePane
						of: pane
						to: (axis paneBefore: active)
						in: document ] ]
]
