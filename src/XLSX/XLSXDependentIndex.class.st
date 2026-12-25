"
I find the areas of a sheet that share a cell with another area, and I forget them then. A formula that lost its result does not need to be found again, so a long chain of formulas does not make me look at the same areas each time.

I cut an area in blocks of columns, and the size of a block is a power of two. So even a very wide area has few of them.

	index := XLSXDependentIndex new.
	index add: (XLSXArea from: 'A1:B9') value: #first.
	index takeIntersecting: (XLSXArea from: 'B2') do: [ :value | value ]	""a value may come more than once""
"
Class {
	#name : 'XLSXDependentIndex',
	#superclass : 'Object',
	#instVars : [
		'blocks'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'adding' }
XLSXDependentIndex >> add: anArea value: anObject [
	"Answer how many blocks of columns the area needs."

	| count |
	count := 0.
	self blocksFrom: anArea firstColumn - 1 to: anArea lastColumn do: [ :key |
			count := count + 1.
			(blocks at: key ifAbsentPut: [ XLSXDependentRows new ]) from: anArea firstRow to: anArea lastRow put: anObject ].
	^ count
]

{ #category : 'private' }
XLSXDependentIndex >> blocksFrom: start to: stop do: aBlock [
	"The fewest blocks that make these columns, which count from zero, without the last one. A block with an odd number at one of the ends cannot be half of a larger one."

	| low high level |
	low := start.
	high := stop.
	level := 0.
	[ low < high ] whileTrue: [
			low odd ifTrue: [
					aBlock value: (self keyOf: low at: level).
					low := low + 1 ].
			high odd ifTrue: [
					high := high - 1.
					aBlock value: (self keyOf: high at: level) ].
			low := low // 2.
			high := high // 2.
			level := level + 1 ]
]

{ #category : 'initialization' }
XLSXDependentIndex >> initialize [

	super initialize.
	blocks := Dictionary new
]

{ #category : 'private' }
XLSXDependentIndex >> keyOf: aBlockNumber at: aLevel [

	^ aBlockNumber * 16 + aLevel
]

{ #category : 'private' }
XLSXDependentIndex >> keysIntersecting: anArea [
	"The blocks that I have with one of these columns."

	| keys first last |
	first := anArea firstColumn - 1.
	last := anArea lastColumn - 1.
	last - first < blocks size ifFalse: [
			^ blocks keys select: [ :key |
					  | level |
					  level := key \\ 16.
					  key // 16 between: (first bitShift: level negated) and: (last bitShift: level negated) ] ].
	keys := OrderedCollection new.
	0 to: 14 do: [ :level |
			(first bitShift: level negated) to: (last bitShift: level negated) do: [ :block |
					| key |
					key := self keyOf: block at: level.
					(blocks includesKey: key) ifTrue: [ keys add: key ] ] ].
	^ keys
]

{ #category : 'removing' }
XLSXDependentIndex >> takeIntersecting: anArea do: aBlock [
	"Evaluate the block with the value of each area that shares a cell with this one, and forget the area. A value may come more than once."

	(self keysIntersecting: anArea) do: [ :key |
			| rows |
			rows := blocks at: key.
			rows takeFrom: anArea firstRow to: anArea lastRow do: aBlock.
			rows isEmpty ifTrue: [ blocks removeKey: key ] ]
]
