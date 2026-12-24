"
I am a name in an XML document, kept once by the scanner that met it. Two tags with the same name have the same XLSXXMLName, so names are compared by identity.

	name qualifiedName.	""'x:row'""
	name prefix.	""'x'""
	name localName.	""#row""
"
Class {
	#name : 'XLSXXMLName',
	#superclass : 'Object',
	#instVars : [
		'bytes',
		'qualifiedName',
		'prefix',
		'localName',
		'next'
	],
	#category : 'XLSX-XML',
	#package : 'XLSX',
	#tag : 'XML'
}

{ #category : 'instance creation' }
XLSXXMLName class >> on: aByteArray [

	^ self new setBytes: aByteArray
]

{ #category : 'accessing' }
XLSXXMLName >> bytes [
	^ bytes
]

{ #category : 'checking' }
XLSXXMLName >> checkName [

	| first |
	qualifiedName isEmpty ifTrue: [ self signalBadName ].
	first := qualifiedName first.
	(first isLetter or: [ first = $_ or: [ first = $: or: [ first charCode > 127 ] ] ]) ifFalse: [ self signalBadName ].
	(qualifiedName includesAny: '<>&"''') ifTrue: [ self signalBadName ]
]

{ #category : 'testing' }
XLSXXMLName >> declaresNamespace [

	^ prefix = 'xmlns' or: [ qualifiedName = 'xmlns' ]
]

{ #category : 'accessing' }
XLSXXMLName >> localName [
	^ localName
]

{ #category : 'testing' }
XLSXXMLName >> matches: aByteArray from: start to: stop [

	| offset |
	bytes size = (stop - start + 1) ifFalse: [ ^ false ].
	offset := start - 1.
	1 to: bytes size do: [ :index | (bytes at: index) = (aByteArray at: offset + index) ifFalse: [ ^ false ] ].
	^ true
]

{ #category : 'accessing' }
XLSXXMLName >> next [
	^ next
]

{ #category : 'accessing' }
XLSXXMLName >> next: aName [
	next := aName
]

{ #category : 'accessing' }
XLSXXMLName >> prefix [
	^ prefix
]

{ #category : 'accessing' }
XLSXXMLName >> qualifiedName [
	^ qualifiedName
]

{ #category : 'initialization' }
XLSXXMLName >> setBytes: aByteArray [

	| colon |
	bytes := aByteArray.
	qualifiedName := [ aByteArray utf8Decoded ]
		                 on: ZnCharacterEncodingError
		                 do: [ self signalBadName ].
	self checkName.
	colon := qualifiedName indexOf: $:.
	colon = 0 ifFalse: [ prefix := qualifiedName first: colon - 1 ].
	localName := (qualifiedName allButFirst: colon) asSymbol
]

{ #category : 'signalling' }
XLSXXMLName >> signalBadName [

	XLSXFormatError signal: ('The XML is not well formed: {1} is not a name.' format: { bytes asString printString })
]
