"
I write bytes again with some ranges replaced. What is between two ranges is copied as it is, except the ranges that were removed.

	splicer := XLSXSplicer new setBytes: bytes writer: writer from: 0 removed: #().
	splicer copyTo: 10.
	writer nextPutAll: '<new/>'.
	splicer skipTo: 20.
	splicer copyTo: bytes size
"
Class {
	#name : 'XLSXSplicer',
	#superclass : 'Object',
	#instVars : [
		'bytes',
		'writer',
		'position',
		'removedRanges',
		'nextRange'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'writing' }
XLSXSplicer >> copyTo: anOffset [

	[ nextRange <= removedRanges size and: [ (removedRanges at: nextRange) last <= anOffset ] ] whileTrue: [
			| range |
			range := removedRanges at: nextRange.
			writer nextPutBytes: bytes from: position + 1 to: range first.
			position := range last.
			nextRange := nextRange + 1 ].
	writer nextPutBytes: bytes from: position + 1 to: anOffset.
	position := anOffset
]

{ #category : 'initialization' }
XLSXSplicer >> setBytes: aByteArray writer: aWriter from: anOffset removed: ranges [
	"The offsets count from 0. A removed range has its start and its stop."

	bytes := aByteArray.
	writer := aWriter.
	position := anOffset.
	removedRanges := ranges asArray sort: [ :a :b | a first <= b first ].
	nextRange := 1
]

{ #category : 'writing' }
XLSXSplicer >> skipTo: anOffset [

	position := anOffset
]
