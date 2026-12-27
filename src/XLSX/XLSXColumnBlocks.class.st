"
I keep areas by blocks of columns. The size of a block is a power of two, so even a very wide area needs few of them. My subclasses say what a block holds.
"
Class {
	#name : 'XLSXColumnBlocks',
	#superclass : 'Object',
	#instVars : [
		'blocks'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'testing' }
XLSXColumnBlocks class >> isAbstract [

	^ self == XLSXColumnBlocks
]

{ #category : 'adding' }
XLSXColumnBlocks >> add: anArea value: anObject [
	"Answer how many blocks of columns the area needs."

	| count |
	count := 0.
	self blocksFrom: anArea firstColumn - 1 to: anArea lastColumn do: [ :key |
			count := count + 1.
			(blocks at: key ifAbsentPut: [ self newBlock ]) from: anArea firstRow to: anArea lastRow put: anObject ].
	^ count
]

{ #category : 'private' }
XLSXColumnBlocks >> blocksFrom: start to: stop do: aBlock [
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
XLSXColumnBlocks >> initialize [

	super initialize.
	blocks := Dictionary new
]

{ #category : 'private' }
XLSXColumnBlocks >> keyOf: aBlockNumber at: aLevel [

	^ aBlockNumber * 16 + aLevel
]

{ #category : 'private' }
XLSXColumnBlocks >> newBlock [
	"It understands #from:to:put:, with the first and the last row of an area."

	^ self subclassResponsibility
]
