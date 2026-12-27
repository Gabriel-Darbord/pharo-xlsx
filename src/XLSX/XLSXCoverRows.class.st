"
I hold ranges of rows, each with a value, and find one that has a row. I sort the ranges by their first row. For each of them I note the range that ends last among those until there: when that one does not reach the row, none does.

	rows := XLSXCoverRows new.
	rows from: 5 to: 9 put: #first.
	rows at: 7	""#first""
"
Class {
	#name : 'XLSXCoverRows',
	#superclass : 'Object',
	#instVars : [
		'ranges',
		'starts',
		'longest'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'accessing' }
XLSXCoverRows >> at: aRow [
	"The value of a range that has the row, or nil."

	| index range |
	starts ifNil: [ self sortRanges ].
	index := self indexOfLastStartUntil: aRow.
	index = 0 ifTrue: [ ^ nil ].
	range := longest at: index.
	^ range second >= aRow ifTrue: [ range third ]
]

{ #category : 'adding' }
XLSXCoverRows >> from: start to: stop put: anObject [

	starts := longest := nil.
	ranges add: {
			start.
			stop.
			anObject }
]

{ #category : 'private' }
XLSXCoverRows >> indexOfLastStartUntil: aRow [

	| low high |
	low := 0.
	high := starts size.
	[ low < high ] whileTrue: [
			| middle |
			middle := low + high + 1 // 2.
			(starts at: middle) <= aRow
				ifTrue: [ low := middle ]
				ifFalse: [ high := middle - 1 ] ].
	^ low
]

{ #category : 'initialization' }
XLSXCoverRows >> initialize [

	super initialize.
	ranges := OrderedCollection new
]

{ #category : 'private' }
XLSXCoverRows >> sortRanges [

	| sorted longestYet |
	sorted := ranges asArray sort: [ :a :b | a first <= b first ].
	starts := sorted collect: [ :each | each first ].
	longestYet := nil.
	longest := sorted collect: [ :each |
			           longestYet := (longestYet isNil or: [ longestYet second < each second ])
				                         ifTrue: [ each ]
				                         ifFalse: [ longestYet ] ]
]
