"
I write XML as UTF-8 bytes on a binary stream, through a buffer. I am what makes it possible to write a sheet of many rows without holding it.

	writer := XLSXXMLWriter on: binaryStream.
	writer
		nextPutAll: '<t>';
		nextPutText: 'Salt & pepper';
		nextPutAll: '</t>';
		flush
"
Class {
	#name : 'XLSXXMLWriter',
	#superclass : 'Object',
	#instVars : [
		'stream',
		'buffer',
		'position'
	],
	#category : 'XLSX-XML',
	#package : 'XLSX',
	#tag : 'XML'
}

{ #category : 'instance creation' }
XLSXXMLWriter class >> bytesFrom: aBlock [
	"The bytes that the block writes on the writer it gets."

	^ ByteArray streamContents: [ :stream |
			  | writer |
			  writer := self on: stream.
			  aBlock value: writer.
			  writer flush ]
]

{ #category : 'private' }
XLSXXMLWriter class >> entityFor: aCharacter [

	aCharacter = $& ifTrue: [ ^ '&amp;' ].
	aCharacter = $< ifTrue: [ ^ '&lt;' ].
	aCharacter = $> ifTrue: [ ^ '&gt;' ].
	aCharacter = $" ifTrue: [ ^ '&quot;' ].
	^ '&#{1};' format: { aCharacter charCode }
]

{ #category : 'converting' }
XLSXXMLWriter class >> escaped: aString [
	"The string as text between two tags."

	^ self replace: '<&>' , String cr in: aString
]

{ #category : 'converting' }
XLSXXMLWriter class >> escapedAttribute: aString [
	"The string as the value of an attribute between double quotes."

	^ self replace: '<&>"' , String crlf , String tab in: aString
]

{ #category : 'instance creation' }
XLSXXMLWriter class >> on: aBinaryStream [

	^ self new setStream: aBinaryStream
]

{ #category : 'private' }
XLSXXMLWriter class >> replace: characters in: aString [

	(aString includesAny: characters) ifFalse: [ ^ aString ].
	^ String streamContents: [ :stream |
			  aString do: [ :each |
					  (characters includes: each)
						  ifTrue: [ stream nextPutAll: (self entityFor: each) ]
						  ifFalse: [ stream nextPut: each ] ] ]
]

{ #category : 'writing' }
XLSXXMLWriter >> flush [

	stream next: position putAll: buffer startingAt: 1.
	position := 0
]

{ #category : 'writing' }
XLSXXMLWriter >> nextPutAll: aString [
	"Write markup, or text that is already escaped."

	| size |
	size := aString size.
	(size > 4096 or: [ aString isWideString ]) ifTrue: [ ^ self nextPutBytes: aString utf8Encoded ].
	self reserve: size * 2.
	1 to: size do: [ :index |
			| code |
			code := (aString at: index) charCode.
			code < 128
				ifTrue: [ buffer at: (position := position + 1) put: code ]
				ifFalse: [ self putCode: code ] ]
]

{ #category : 'writing' }
XLSXXMLWriter >> nextPutAttribute: aString [

	self nextPutAll: (self class escapedAttribute: aString)
]

{ #category : 'writing' }
XLSXXMLWriter >> nextPutBytes: aByteArray [

	self nextPutBytes: aByteArray from: 1 to: aByteArray size
]

{ #category : 'writing' }
XLSXXMLWriter >> nextPutBytes: aByteArray from: start to: stop [

	| size |
	size := stop - start + 1.
	size <= 0 ifTrue: [ ^ self ].
	self reserve: size.
	size > buffer size ifTrue: [ ^ stream next: size putAll: aByteArray startingAt: start ].
	buffer
		replaceFrom: position + 1
		to: position + size
		with: aByteArray
		startingAt: start.
	position := position + size
]

{ #category : 'writing' }
XLSXXMLWriter >> nextPutText: aString [
	"Write the string between two tags, with entities where XML needs them."

	1 to: aString size do: [ :index |
			| code |
			code := (aString at: index) charCode.
			self reserve: 8.
			(code < 128 and: [ code ~= 38 and: [ code ~= 60 and: [ code ~= 62 and: [ code ~= 13 ] ] ] ])
				ifTrue: [ buffer at: (position := position + 1) put: code ]
				ifFalse: [
						code < 128
							ifTrue: [ self nextPutAll: (self class entityFor: (Character value: code)) ]
							ifFalse: [ self putCode: code ] ] ]
]

{ #category : 'writing' }
XLSXXMLWriter >> print: aNumber [

	self nextPutAll: aNumber printString
]

{ #category : 'private' }
XLSXXMLWriter >> putByte: anInteger [

	buffer at: (position := position + 1) put: anInteger
]

{ #category : 'private' }
XLSXXMLWriter >> putCode: anInteger [
	"Write a character outside ASCII as UTF-8. There is room for it."

	anInteger < 16r800
		ifTrue: [ self putByte: 16rC0 + (anInteger bitShift: -6) ]
		ifFalse: [
				anInteger < 16r10000
					ifTrue: [ self putByte: 16rE0 + (anInteger bitShift: -12) ]
					ifFalse: [
							self putByte: 16rF0 + (anInteger bitShift: -18).
							self putByte: 16r80 + ((anInteger bitShift: -12) bitAnd: 63) ].
				self putByte: 16r80 + ((anInteger bitShift: -6) bitAnd: 63) ].
	self putByte: 16r80 + (anInteger bitAnd: 63)
]

{ #category : 'private' }
XLSXXMLWriter >> reserve: anInteger [
	"Make room for so many bytes, which are fewer than the buffer has."

	position + anInteger > buffer size ifTrue: [ self flush ]
]

{ #category : 'initialization' }
XLSXXMLWriter >> setStream: aBinaryStream [

	stream := aBinaryStream.
	buffer := ByteArray new: 32768.
	position := 0
]
