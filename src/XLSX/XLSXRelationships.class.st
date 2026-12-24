"
I am the relationships that leave from one part, or from the package itself when my source has no name. A sheet finds its comments and its charts through me.

	workbookPart relationships at: 'rId1'.
	workbookPart relationships ofType: 'worksheet'.
	workbookPart relationships addType: 'worksheet' target: 'worksheets/sheet2.xml'	""answers the new identifier""
"
Class {
	#name : 'XLSXRelationships',
	#superclass : 'Object',
	#instVars : [
		'source',
		'part',
		'relationships'
	],
	#category : 'XLSX-Package',
	#package : 'XLSX',
	#tag : 'Package'
}

{ #category : 'instance creation' }
XLSXRelationships class >> from: aPart [

	^ self new setSource: aPart
]

{ #category : 'accessing' }
XLSXRelationships class >> namespace [

	^ 'http://schemas.openxmlformats.org/package/2006/relationships'
]

{ #category : 'accessing' }
XLSXRelationships class >> partNameFor: aPartName [

	| slash |
	slash := aPartName lastIndexOf: $/.
	^ '{1}_rels/{2}.rels' format: {
			  (aPartName first: slash).
			  (aPartName allButFirst: slash) }
]

{ #category : 'private' }
XLSXRelationships >> add: aType target: aTarget mode: aString [

	| id document |
	self createPart.
	id := self unusedId.
	document := part document.
	document
		add: ('<{1} Id="{2}" Type="{3}" Target="{4}"{5}/>' format: {
					 (document prefixed: 'Relationship').
					 id.
					 aType.
					 (XLSXXMLWriter escapedAttribute: aTarget).
					 aString })
		to: document root.
	relationships := nil.
	^ id
]

{ #category : 'editing' }
XLSXRelationships >> addType: aString externalTarget: aTarget [

	^ self add: (self wholeType: aString) target: aTarget mode: ' TargetMode="External"'
]

{ #category : 'editing' }
XLSXRelationships >> addType: aString target: aTarget [
	"Add a relationship to a part, and answer its identifier. The type is a last word, such as 'worksheet'."

	^ self add: (self wholeType: aString) target: aTarget mode: ''
]

{ #category : 'accessing' }
XLSXRelationships >> at: aString [
	"The relationship with this identifier, or nil."

	^ self relationships detect: [ :each | each id = aString ] ifNone: [ nil ]
]

{ #category : 'private' }
XLSXRelationships >> createPart [

	part ifNotNil: [ ^ self ].
	part := source package
		        addPartNamed: (self class partNameFor: source name)
		        contentType: 'application/vnd.openxmlformats-package.relationships+xml'
		        contents:
			        ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="{1}"/>' format: { self class namespace })
				        utf8Encoded
]

{ #category : 'enumerating' }
XLSXRelationships >> do: aBlock [

	self relationships do: aBlock
]

{ #category : 'accessing' }
XLSXRelationships >> ofType: aString [

	^ self relationships select: [ :each | each type = aString ]
]

{ #category : 'accessing' }
XLSXRelationships >> part [
	^ part
]

{ #category : 'accessing' }
XLSXRelationships >> partOfType: aString [
	"The part that the first relationship of this type leads to, or nil."

	^ (self ofType: aString) detect: [ :each | each part isNotNil ] ifFound: [ :relationship | relationship part ] ifNone: [ nil ]
]

{ #category : 'accessing' }
XLSXRelationships >> relationships [

	^ relationships ifNil: [
			  relationships := part
				                   ifNil: [ #(  ) ]
				                   ifNotNil: [
				                   (part document root elementsNamed: #Relationship) collect: [ :each |
					                   XLSXRelationship new setElement: each source: source ] ] ]
]

{ #category : 'editing' }
XLSXRelationships >> remove: aRelationship [

	(part document root elementsNamed: #Relationship)
		detect: [ :each | (each attributeAt: #Id) = aRelationship id ]
		ifFound: [ :element | part document removeElement: element ].
	relationships := nil
]

{ #category : 'initialization' }
XLSXRelationships >> setSource: aPart [

	source := aPart.
	part := source package partNamed: (self class partNameFor: source name)
]

{ #category : 'accessing' }
XLSXRelationships >> source [
	^ source
]

{ #category : 'private' }
XLSXRelationships >> unusedId [

	| used number |
	used := self relationships collect: [ :each | each id asLowercase ] as: Set.
	number := 1.
	[ used includes: 'rid' , number printString ] whileTrue: [ number := number + 1 ].
	^ 'rId' , number printString
]

{ #category : 'private' }
XLSXRelationships >> wholeType: aString [
	"The strict variant of the format has other addresses for the same types."

	| isStrict |
	isStrict := self relationships anySatisfy: [ :each | each isStrict ].
	^ (isStrict
		   ifTrue: [ 'http://purl.oclc.org/ooxml/officeDocument/relationships/' ]
		   ifFalse: [ 'http://schemas.openxmlformats.org/officeDocument/2006/relationships/' ]) , aString
]
