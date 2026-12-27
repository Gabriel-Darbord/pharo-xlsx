"
I keep values by a number, such as the one of a row, and find those between two numbers without trying all the others. For that I count my numbers in blocks of 32, of 1024 and of 32768. With few numbers I need no blocks.

	values := XLSXNumberedValues new.
	values at: 7 ifAbsentPut: [ #seven ].
	values keysFrom: 1 to: 100000	""an OrderedCollection(7)""
"
Class {
	#name : 'XLSXNumberedValues',
	#superclass : 'Object',
	#instVars : [
		'values',
		'counts'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'private' }
XLSXNumberedValues >> addKeysFrom: first to: last level: aLevel to: found [
	"A block without any of my numbers is left out as a whole."

	| shift count |
	aLevel = 0 ifTrue: [ ^ first to: last do: [ :each | (values includesKey: each) ifTrue: [ found add: each ] ] ].
	shift := 5 * aLevel.
	count := counts at: aLevel.
	(first bitShift: shift negated) to: (last bitShift: shift negated) do: [ :block |
			(count includesKey: block) ifTrue: [
					self
						addKeysFrom: (first max: (block bitShift: shift))
						to: (last min: (block + 1 bitShift: shift) - 1)
						level: aLevel - 1
						to: found ] ]
]

{ #category : 'accessing' }
XLSXNumberedValues >> at: aNumber [

	^ values at: aNumber
]

{ #category : 'accessing' }
XLSXNumberedValues >> at: aNumber ifAbsentPut: aBlock [

	^ values at: aNumber ifAbsent: [
			  counts ifNotNil: [ self count: aNumber by: 1 ].
			  values at: aNumber put: aBlock value.
			  (counts isNil and: [ values size > self maximumSizeWithoutBlocks ]) ifTrue: [ self makeBlocks ].
			  values at: aNumber ]
]

{ #category : 'private' }
XLSXNumberedValues >> count: aNumber by: anInteger [
	"A block without numbers goes."

	counts withIndexDo: [ :count :level |
			| block sum |
			block := aNumber bitShift: -5 * level.
			sum := (count at: block ifAbsent: [ 0 ]) + anInteger.
			sum = 0
				ifTrue: [ count removeKey: block ]
				ifFalse: [ count at: block put: sum ] ]
]

{ #category : 'initialization' }
XLSXNumberedValues >> initialize [

	super initialize.
	values := Dictionary new
]

{ #category : 'testing' }
XLSXNumberedValues >> isEmpty [

	^ values isEmpty
]

{ #category : 'accessing' }
XLSXNumberedValues >> keysFrom: first to: last [
	"My numbers between these two, in no order."

	| found |
	counts ifNil: [ ^ values keys select: [ :each | each between: first and: last ] ].
	found := OrderedCollection new.
	self
		addKeysFrom: first
		to: last
		level: counts size
		to: found.
	^ found
]

{ #category : 'private' }
XLSXNumberedValues >> makeBlocks [

	counts := (1 to: 3) collect: [ :each | Dictionary new ].
	values keysDo: [ :each | self count: each by: 1 ]
]

{ #category : 'private' }
XLSXNumberedValues >> maximumSizeWithoutBlocks [

	^ 32
]

{ #category : 'removing' }
XLSXNumberedValues >> removeKey: aNumber [
	"Answer its value."

	| value |
	value := values removeKey: aNumber.
	counts ifNotNil: [ self count: aNumber by: -1 ].
	^ value
]

{ #category : 'accessing' }
XLSXNumberedValues >> size [

	^ values size
]
