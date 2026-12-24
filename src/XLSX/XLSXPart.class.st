"
I am one part of a package: a sheet, the styles, a picture. I read my bytes when they are asked for. I am written back with the same compressed bytes unless my document was edited or a block writes me.

	part contents.	""all the bytes""
	part scanner.	""to read the XML a buffer at a time""
	part document.	""to read a small XML part as a tree, and to edit it""
	part contentsBlock: [ :stream | stream nextPutAll: bytes ]
"
Class {
	#name : 'XLSXPart',
	#superclass : 'Object',
	#instVars : [
		'package',
		'name',
		'member',
		'document',
		'originalBytes',
		'contentsBlock',
		'isEncodedAsUTF8',
		'newContents'
	],
	#category : 'XLSX-Package',
	#package : 'XLSX',
	#tag : 'Package'
}

{ #category : 'accessing' }
XLSXPart >> contentType [

	^ package contentTypes typeOf: name
]

{ #category : 'accessing' }
XLSXPart >> contents [

	contentsBlock ifNotNil: [ ^ ByteArray streamContents: [ :stream | contentsBlock value: stream ] ].
	^ self isDocumentEdited
		  ifTrue: [ document bytes ]
		  ifFalse: [ self unchangedContents ]
]

{ #category : 'accessing' }
XLSXPart >> contents: aByteArray [

	document := nil.
	newContents := aByteArray
]

{ #category : 'accessing' }
XLSXPart >> contentsBlock: aBlock [
	contentsBlock := aBlock
]

{ #category : 'private' }
XLSXPart >> describingErrorsDo: aBlock [
	"An error about XML says in which part it is."

	^ aBlock
		  on: XLSXFormatError , XLSXDangerousFileError
		  do: [ :error |
				  (error messageText includesSubstring: name) ifTrue: [ error pass ].
				  error class new signal: ('{1}: {2}' format: {
							   name.
							   error messageText }) ]
]

{ #category : 'accessing' }
XLSXPart >> document [

	document ifNil: [
			document := self describingErrorsDo: [ XLSXDocument on: self unchangedContents limits: package limits ].
			originalBytes := document bytes ].
	^ document
]

{ #category : 'accessing' }
XLSXPart >> folder [
	"My name up to the last slash."

	^ name first: (name lastIndexOf: $/)
]

{ #category : 'testing' }
XLSXPart >> isChanged [
	"Whether my bytes are no longer those of the file."

	^ member isNil or: [ newContents isNotNil or: [ self isWrittenByBlock or: [ self isDocumentEdited ] ] ]
]

{ #category : 'testing' }
XLSXPart >> isDocumentEdited [

	^ document isNotNil and: [ document bytes ~~ originalBytes ]
]

{ #category : 'testing' }
XLSXPart >> isInUTF8 [

	| start |
	^ isEncodedAsUTF8 ifNil: [
			  start := ByteArray new: (member size min: 200).
			  member readStream readInto: start startingAt: 1 count: start size.
			  isEncodedAsUTF8 := (XLSXXMLScanner encodingOf: start) = 'utf-8' ]
]

{ #category : 'testing' }
XLSXPart >> isWrittenByBlock [

	^ contentsBlock isNotNil
]

{ #category : 'accessing' }
XLSXPart >> member [
	^ member
]

{ #category : 'accessing' }
XLSXPart >> name [
	^ name
]

{ #category : 'accessing' }
XLSXPart >> package [
	^ package
]

{ #category : 'printing' }
XLSXPart >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: name;
		nextPut: $)
]

{ #category : 'accessing' }
XLSXPart >> relationships [

	^ XLSXRelationships from: self
]

{ #category : 'accessing' }
XLSXPart >> scanner [
	"A scanner at the start of my XML. It does not hold all of it, unless the encoding is a rare one."

	^ self describingErrorsDo: [
			  (self isChanged
				   ifTrue: [ XLSXXMLScanner on: self contents ]
				   ifFalse: [
						   self isInUTF8
							   ifTrue: [ XLSXXMLScanner onStream: member readStream ]
							   ifFalse: [ XLSXXMLScanner on: member contents ] ]) maximumDepth: package limits maximumDepth ]
]

{ #category : 'initialization' }
XLSXPart >> setPackage: aPackage name: aString member: aMember [

	package := aPackage.
	name := aString.
	member := aMember
]

{ #category : 'private' }
XLSXPart >> unchangedContents [
	"My bytes without the edits of my document."

	newContents ifNotNil: [ ^ newContents ].
	^ member ifNil: [ #[  ] ] ifNotNil: [ member contents ]
]

{ #category : 'writing' }
XLSXPart >> writeOn: anArchiveWriter [

	contentsBlock ifNotNil: [ ^ anArchiveWriter addMemberNamed: name streamDo: contentsBlock ].
	self isChanged
		ifTrue: [ anArchiveWriter addMemberNamed: name contents: self contents ]
		ifFalse: [ anArchiveWriter copyMember: member ]
]
