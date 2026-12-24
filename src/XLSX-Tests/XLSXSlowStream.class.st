"
I answer my bytes one at a time, as a slow stream may do.

	(XLSXSlowStream on: #[ 1 2 3 ]) readInto: buffer startingAt: 1 count: 3	""answers 1""
"
Class {
	#name : 'XLSXSlowStream',
	#superclass : 'Object',
	#instVars : [
		'bytes',
		'position'
	],
	#category : 'XLSX-Tests-XML',
	#package : 'XLSX-Tests',
	#tag : 'XML'
}

{ #category : 'instance creation' }
XLSXSlowStream class >> on: aByteArray [

	^ self new setBytes: aByteArray
]

{ #category : 'reading' }
XLSXSlowStream >> readInto: aByteArray startingAt: start count: anInteger [

	position < bytes size ifFalse: [ ^ 0 ].
	position := position + 1.
	aByteArray at: start put: (bytes at: position).
	^ 1
]

{ #category : 'initialization' }
XLSXSlowStream >> setBytes: aByteArray [

	bytes := aByteArray.
	position := 0
]
