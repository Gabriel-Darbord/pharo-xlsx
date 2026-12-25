"
I am an element of an XLSXDocument, with my place in the bytes of the document. My names are without their prefix, because each program chooses its own.

	sheets := document root elementNamed: #sheets.
	sheets elements collect: [ :each | each attributeAt: #name ]
"
Class {
	#name : 'XLSXElement',
	#superclass : 'Object',
	#instVars : [
		'name',
		'attributes',
		'elements',
		'text',
		'start',
		'contentStart',
		'contentStop',
		'stop'
	],
	#category : 'XLSX-XML',
	#package : 'XLSX',
	#tag : 'XML'
}

{ #category : 'initialization' }
XLSXElement >> addElement: anElement [

	elements isEmpty ifTrue: [ elements := OrderedCollection new ].
	elements add: anElement
]

{ #category : 'accessing' }
XLSXElement >> attributeAt: aSymbol [
	"The value of the attribute with this name and no prefix, or nil."

	^ (self attributeNamed: aSymbol) ifNotNil: [ :attribute | attribute value ]
]

{ #category : 'accessing' }
XLSXElement >> attributeAt: aSymbol ifAbsent: aBlock [

	^ (self attributeAt: aSymbol) ifNil: [ aBlock value ]
]

{ #category : 'accessing' }
XLSXElement >> attributeNamed: aSymbol [

	^ attributes detect: [ :each | each localName == aSymbol and: [ each prefix isNil ] ] ifNone: [ nil ]
]

{ #category : 'accessing' }
XLSXElement >> attributes [
	^ attributes
]

{ #category : 'testing' }
XLSXElement >> booleanAt: aSymbol [

	^ self booleanAt: aSymbol default: false
]

{ #category : 'testing' }
XLSXElement >> booleanAt: aSymbol default: aBoolean [

	| value |
	value := (self attributeAt: aSymbol) ifNil: [ ^ aBoolean ].
	^ #( '1' 'true' 'on' ) includes: value
]

{ #category : 'accessing' }
XLSXElement >> contentStart [
	^ contentStart
]

{ #category : 'accessing' }
XLSXElement >> contentStart: anOffset [
	contentStart := anOffset
]

{ #category : 'accessing' }
XLSXElement >> contentStop [
	^ contentStop
]

{ #category : 'accessing' }
XLSXElement >> contentStop: anOffset [
	contentStop := anOffset
]

{ #category : 'accessing' }
XLSXElement >> elementNamed: aSymbol [
	"The first element with this name, or nil."

	^ elements detect: [ :each | each name == aSymbol ] ifNone: [ nil ]
]

{ #category : 'accessing' }
XLSXElement >> elements [
	^ elements
]

{ #category : 'accessing' }
XLSXElement >> elementsAt: aSymbol named: anotherSymbol [
	"The elements inside the first element with the first name, such as each sheet of the sheets."

	^ (self elementNamed: aSymbol) ifNil: [ #(  ) ] ifNotNil: [ :element | element elementsNamed: anotherSymbol ]
]

{ #category : 'accessing' }
XLSXElement >> elementsNamed: aSymbol [

	^ elements select: [ :each | each name == aSymbol ]
]

{ #category : 'accessing' }
XLSXElement >> integerAt: aSymbol [

	^ self integerAt: aSymbol ifAbsent: [ nil ]
]

{ #category : 'accessing' }
XLSXElement >> integerAt: aSymbol ifAbsent: aBlock [
	"The attribute as a number. What is not a number counts as absent."

	| value |
	value := (self attributeAt: aSymbol) ifNil: [ ^ aBlock value ].
	value := value trimBoth.
	(value isNotEmpty and: [ value allSatisfy: [ :each | each between: $0 and: $9 ] ]) ifFalse: [ ^ aBlock value ].
	^ value asInteger
]

{ #category : 'testing' }
XLSXElement >> isEmptyElement [
	"Whether the element is written as one tag, without an end tag."

	^ contentStart = stop
]

{ #category : 'accessing' }
XLSXElement >> name [
	"The name without its prefix."

	^ name localName
]

{ #category : 'accessing' }
XLSXElement >> namespace [
	"The namespace that I declare for my own prefix, or nil when I do not. Only a root element is sure to do it."

	^ attributes
		  detect: [ :each |
				  self prefix
					  ifNil: [ each prefix isNil and: [ each localName == #xmlns ] ]
					  ifNotNil: [ :prefix | each declaresNamespace and: [ each localName == prefix asSymbol ] ] ]
		  ifFound: [ :attribute | attribute value ]
		  ifNone: [ nil ]
]

{ #category : 'accessing' }
XLSXElement >> prefix [

	^ name prefix
]

{ #category : 'accessing' }
XLSXElement >> prefixedAttributeAt: aSymbol [
	"The value of the attribute with this name and any prefix, such as r:id, or nil."

	^ attributes
		  detect: [ :each | each localName == aSymbol and: [ each prefix isNotNil and: [ each declaresNamespace not ] ] ]
		  ifFound: [ :attribute | attribute value ]
		  ifNone: [ nil ]
]

{ #category : 'printing' }
XLSXElement >> printOn: aStream [

	super printOn: aStream.
	name ifNotNil: [
			aStream
				nextPutAll: ' <';
				nextPutAll: self qualifiedName;
				nextPut: $> ]
]

{ #category : 'accessing' }
XLSXElement >> qualifiedName [

	^ name qualifiedName
]

{ #category : 'initialization' }
XLSXElement >> setName: aName attributes: anArray start: anOffset [

	name := aName.
	attributes := anArray.
	elements := #(  ).
	text := ''.
	start := anOffset
]

{ #category : 'accessing' }
XLSXElement >> start [
	^ start
]

{ #category : 'accessing' }
XLSXElement >> stop [
	^ stop
]

{ #category : 'accessing' }
XLSXElement >> stop: anOffset [
	stop := anOffset
]

{ #category : 'accessing' }
XLSXElement >> text [
	^ text
]

{ #category : 'accessing' }
XLSXElement >> text: aString [
	text := aString
]

{ #category : 'enumerating' }
XLSXElement >> withAllElementsDo: aBlock [

	aBlock value: self.
	elements do: [ :each | each withAllElementsDo: aBlock ]
]
