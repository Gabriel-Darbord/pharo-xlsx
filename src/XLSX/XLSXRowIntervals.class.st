"
I hold ranges of rows, each with a value, and find those that hold a row. A range goes to the smallest block of rows that holds all of it, and the size of a block is a power of two. So I look at one block of each size and not at all the ranges.

	intervals := XLSXRowIntervals new.
	intervals from: 5 to: 9 put: #first.
	intervals at: 7 do: [ :value | value ]
"
Class {
	#name : 'XLSXRowIntervals',
	#superclass : 'Object',
	#instVars : [
		'bins'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'enumerating' }
XLSXRowIntervals >> at: aRow do: aBlock [

	0 to: 20 do: [ :level |
			bins
				at: (self binOf: aRow at: level)
				ifPresent: [ :entries |
				entries do: [ :each | (aRow between: each first and: each second) ifTrue: [ aBlock value: each last ] ] ] ]
]

{ #category : 'private' }
XLSXRowIntervals >> binOf: aRow at: aLevel [

	^ (aRow - 1 bitShift: aLevel negated) * 32 + aLevel
]

{ #category : 'enumerating' }
XLSXRowIntervals >> from: start to: stop do: aBlock [

	start = stop ifTrue: [ ^ self at: start do: aBlock ].
	bins do: [ :entries |
		entries do: [ :each | (each first <= stop and: [ start <= each second ]) ifTrue: [ aBlock value: each last ] ] ]
]

{ #category : 'accessing' }
XLSXRowIntervals >> from: start to: stop put: anObject [

	| level |
	level := (start - 1 bitXor: stop - 1) highBit.
	(bins at: (self binOf: start at: level) ifAbsentPut: [ OrderedCollection new ]) add: {
			start.
			stop.
			anObject }
]

{ #category : 'initialization' }
XLSXRowIntervals >> initialize [

	super initialize.
	bins := Dictionary new
]
