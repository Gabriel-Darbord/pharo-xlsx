"
I hold ranges of rows, each with a value, and I forget a range once it is found. A range goes to the smallest block of rows that holds all of it, and the size of a block is a power of two. So all the ranges of one block cross its middle.

	rows := XLSXDependentRows new.
	rows from: 5 to: 9 put: #first.
	rows takeFrom: 7 to: 7 do: [ :value | value ]
"
Class {
	#name : 'XLSXDependentRows',
	#superclass : 'Object',
	#instVars : [
		'rows',
		'blocks'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'accessing' }
XLSXDependentRows >> from: first to: last put: anObject [

	| level block |
	first = last ifTrue: [ ^ (rows at: first ifAbsentPut: [ OrderedCollection new: 1 ]) add: anObject ].
	level := (first - 1 bitXor: last - 1) highBit.
	block := first - 1 bitShift: level negated.
	((blocks at: level) at: block ifAbsentPut: [ XLSXDependentRanges middle: (block bitShift: level) + (1 bitShift: level - 1) + 1 ])
		from: first
		to: last
		put: anObject
]

{ #category : 'initialization' }
XLSXDependentRows >> initialize [

	super initialize.
	rows := Dictionary new.
	blocks := (1 to: 20) collect: [ :level | Dictionary new ]
]

{ #category : 'testing' }
XLSXDependentRows >> isEmpty [

	^ rows isEmpty and: [ blocks allSatisfy: [ :each | each isEmpty ] ]
]

{ #category : 'private' }
XLSXDependentRows >> keysOf: aDictionary from: first to: last [
	"The keys between the two numbers. I try the numbers or the keys, whichever are fewer."

	^ last - first < aDictionary size
		  ifTrue: [ (first to: last) select: [ :each | aDictionary includesKey: each ] ]
		  ifFalse: [ aDictionary keys select: [ :each | each between: first and: last ] ]
]

{ #category : 'removing' }
XLSXDependentRows >> takeFrom: first to: last do: aBlock [
	"Evaluate the block with the value of each range that has one of these rows, and forget the range. A value may come more than once."

	(self keysOf: rows from: first to: last) do: [ :each | (rows removeKey: each) do: aBlock ].
	blocks withIndexDo: [ :ranges :level |
			ranges ifNotEmpty: [
					(self keysOf: ranges from: (first - 1 bitShift: level negated) to: (last - 1 bitShift: level negated)) do: [ :key |
							| found |
							found := ranges at: key.
							found takeFrom: first to: last do: aBlock.
							found isEmpty ifTrue: [ ranges removeKey: key ] ] ] ]
]
