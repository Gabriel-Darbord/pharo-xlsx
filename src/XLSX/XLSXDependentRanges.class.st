"
I hold ranges of rows that all cross the same middle, each with a value. Because of that, a row above the middle is in a range when the range starts early enough, and a row below it when the range ends late enough. So I do not look at the ranges that do not match.

	ranges := XLSXDependentRanges middle: 5.
	ranges from: 2 to: 9 put: #first.
	ranges takeFrom: 1 to: 3 do: [ :value | value ]
"
Class {
	#name : 'XLSXDependentRanges',
	#superclass : 'Object',
	#instVars : [
		'middle',
		'byFirst',
		'byLast'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'instance creation' }
XLSXDependentRanges class >> middle: anInteger [
	"The first row of the lower half."

	^ self new setMiddle: anInteger
]

{ #category : 'accessing' }
XLSXDependentRanges >> from: first to: last put: anObject [
	"The middle is after the first row, and at the last one or before it."

	| range |
	range := {
		         first.
		         last.
		         anObject }.
	byFirst add: range.
	byLast add: range
]

{ #category : 'testing' }
XLSXDependentRanges >> isEmpty [
	"Whether all the ranges were found."

	^ byFirst isEmpty or: [ byLast isEmpty ]
]

{ #category : 'initialization' }
XLSXDependentRanges >> setMiddle: anInteger [

	middle := anInteger.
	byFirst := Heap sortBlock: [ :a :b | a first <= b first ].
	byLast := Heap sortBlock: [ :a :b | a second >= b second ]
]

{ #category : 'removing' }
XLSXDependentRanges >> take: aHeap while: aCondition do: aBlock [

	[ aHeap isNotEmpty and: [ aCondition value: aHeap first ] ] whileTrue: [ aBlock value: aHeap removeFirst third ]
]

{ #category : 'removing' }
XLSXDependentRanges >> takeFrom: first to: last do: aBlock [
	"Evaluate the block with the value of each range that has one of these rows, and forget the range. A range that was found from one side may come again from the other."

	last < middle ifTrue: [ ^ self take: byFirst while: [ :range | range first <= last ] do: aBlock ].
	self take: byLast while: [ :range | first < middle or: [ range second >= first ] ] do: aBlock
]
