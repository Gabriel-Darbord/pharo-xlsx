"
I hold how much of a file the library agrees to read. I stop a small archive that would fill the memory.

- maximumPartSize: bytes of one part, once inflated.
- maximumTotalSize: bytes of all the parts, once inflated.
- maximumRatio: how many times larger than its compressed bytes a part may be. A part under a megabyte is never refused for its ratio.
- maximumParts: number of parts in the archive.
- maximumDepth: how deep the XML elements of a part may nest.

A program that trusts its files gives other limits:

	XLSXWorkbook
		fromFile: 'huge.xlsx'
		limits: (XLSXLimits new maximumPartSize: 4 * 1024 ** 3; yourself)
"
Class {
	#name : 'XLSXLimits',
	#superclass : 'Object',
	#instVars : [
		'maximumPartSize',
		'maximumTotalSize',
		'maximumRatio',
		'maximumParts',
		'maximumDepth'
	],
	#category : 'XLSX-Package',
	#package : 'XLSX',
	#tag : 'Package'
}

{ #category : 'checking' }
XLSXLimits >> checkNumberOfParts: anInteger [

	anInteger > maximumParts ifTrue: [
			XLSXDangerousFileError signal: ('The archive has {1} members, and the limit is {2}.' format: {
						 anInteger.
						 maximumParts }) ]
]

{ #category : 'checking' }
XLSXLimits >> checkPart: aName size: size compressedSize: compressedSize [

	size > maximumPartSize ifTrue: [
			XLSXDangerousFileError signal: ('The part {1} has {2} bytes, and the limit is {3}.' format: {
						 aName.
						 size.
						 maximumPartSize }) ].
	(size > self smallPartSize and: [ size > (compressedSize * maximumRatio) ]) ifTrue: [
			XLSXDangerousFileError signal: ('The part {1} is {2} times larger than its compressed bytes, and the limit is {3}.' format: {
						 aName.
						 (size // (compressedSize max: 1)).
						 maximumRatio }) ]
]

{ #category : 'checking' }
XLSXLimits >> checkTotalSize: anInteger [

	anInteger > maximumTotalSize ifTrue: [
			XLSXDangerousFileError signal: ('The parts have {1} bytes together, and the limit is {2}.' format: {
						 anInteger.
						 maximumTotalSize }) ]
]

{ #category : 'initialization' }
XLSXLimits >> initialize [

	super initialize.
	maximumPartSize := 1024 ** 3.
	maximumTotalSize := 4 * (1024 ** 3).
	maximumRatio := 250.
	maximumParts := 100000.
	maximumDepth := 256
]

{ #category : 'accessing' }
XLSXLimits >> maximumDepth [

	^ maximumDepth
]

{ #category : 'accessing' }
XLSXLimits >> maximumDepth: anInteger [

	maximumDepth := anInteger
]

{ #category : 'accessing' }
XLSXLimits >> maximumPartSize [

	^ maximumPartSize
]

{ #category : 'accessing' }
XLSXLimits >> maximumPartSize: anInteger [

	maximumPartSize := anInteger
]

{ #category : 'accessing' }
XLSXLimits >> maximumParts [

	^ maximumParts
]

{ #category : 'accessing' }
XLSXLimits >> maximumParts: anInteger [

	maximumParts := anInteger
]

{ #category : 'accessing' }
XLSXLimits >> maximumRatio [

	^ maximumRatio
]

{ #category : 'accessing' }
XLSXLimits >> maximumRatio: aNumber [

	maximumRatio := aNumber
]

{ #category : 'accessing' }
XLSXLimits >> maximumTotalSize [

	^ maximumTotalSize
]

{ #category : 'accessing' }
XLSXLimits >> maximumTotalSize: anInteger [

	maximumTotalSize := anInteger
]

{ #category : 'accessing' }
XLSXLimits >> smallPartSize [
	"A part that inflates to less than this is harmless, whatever its ratio."

	^ 1024 * 1024
]
