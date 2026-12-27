"
I am a small XML part that I hold as a tree of elements and as bytes. An edit changes a range of bytes. The others stay as they were, with their spaces, their comments and what this library does not know.

	document := XLSXDocument on: bytes.
	sheet := document root elementNamed: #sheet.
	document setAttribute: #name of: sheet to: 'Total'.
	document bytes

After an edit, ask the root again for its elements: the old ones have the old places. To make many edits at once, send #edit: with a block; the tree does not change before the end of the block.
"
Class {
	#name : 'XLSXDocument',
	#superclass : 'Object',
	#instVars : [
		'bytes',
		'root',
		'edits',
		'maximumDepth',
		'source'
	],
	#category : 'XLSX-XML',
	#package : 'XLSX',
	#tag : 'XML'
}

{ #category : 'instance creation' }
XLSXDocument class >> on: aByteArray [

	^ self on: aByteArray limits: XLSXLimits new source: nil
]

{ #category : 'instance creation' }
XLSXDocument class >> on: aByteArray limits: aLimits source: aString [
	"The string names what the bytes are, for the errors."

	^ self new setBytes: (XLSXXMLScanner utf8From: aByteArray) limits: aLimits source: aString
]

{ #category : 'editing' }
XLSXDocument >> add: aString to: anElement [
	"Write the string at the end of the content of the element."

	anElement isEmptyElement ifFalse: [ ^ self insert: aString at: anElement contentStop ].
	self replaceFrom: anElement stop - 2 to: anElement stop with: ('>{1}</{2}>' format: {
				 aString.
				 anElement qualifiedName })
]

{ #category : 'editing' }
XLSXDocument >> add: aString to: anElement before: names [
	"Write the string in the element, before the first element that has one of the names. The schemas give an order to most elements."

	anElement elements
		detect: [ :each | names includes: each name ]
		ifFound: [ :next | self insert: aString at: next start ]
		ifNone: [ self add: aString to: anElement ]
]

{ #category : 'private' }
XLSXDocument >> addText: aString to: anElement [
	"The spaces between elements are not kept in the tree. They stay in the bytes."

	anElement elements isEmpty ifTrue: [ anElement text: anElement text , aString ]
]

{ #category : 'accessing' }
XLSXDocument >> bytes [
	^ bytes
]

{ #category : 'editing' }
XLSXDocument >> edit: aBlock [
	"Evaluate the block, then make all the edits that it asked for. They must not share bytes."

	edits ifNotNil: [ ^ aBlock value ].
	edits := OrderedCollection new.
	[
		aBlock value.
		edits isEmpty ifFalse: [
				bytes := self editedBytes.
				self parse ] ] ensure: [ edits := nil ]
]

{ #category : 'private' }
XLSXDocument >> editedBytes [
	"Edits at the same place are made in the order in which they were asked for, but what is added there comes before what is replaced. An edit inside a range that is removed has no effect."

	| sorted position isRemoved |
	sorted := edits asArray sort: [ :a :b |
			          a key first < b key first or: [
					          a key first = b key first and: [
						          a key last < b key last or: [ a key last = b key last and: [ a value second <= b value second ] ] ] ] ].
	position := 0.
	isRemoved := false.
	^ ByteArray streamContents: [ :stream |
			  sorted do: [ :each |
					  (isRemoved and: [ each key last <= position and: [ each key first < position ] ]) ifFalse: [
							  each key first < position ifTrue: [ self error: 'Two edits share bytes' ].
							  stream
								  next: each key first - position putAll: bytes startingAt: position + 1;
								  nextPutAll: each value first utf8Encoded.
							  position := each key last.
							  isRemoved := each value first isEmpty ] ].
			  stream next: bytes size - position putAll: bytes startingAt: position + 1 ]
]

{ #category : 'private' }
XLSXDocument >> elementFrom: aScanner [

	| attributes element |
	attributes := aScanner attributeCount = 0
		              ifTrue: [ #(  ) ]
		              ifFalse: [
			              Array
				              new: aScanner attributeCount
				              streamContents: [ :stream | aScanner attributesDo: [ :attribute | stream nextPut: attribute ] ] ].
	element := XLSXElement new setName: aScanner xmlName attributes: attributes start: aScanner start.
	element contentStart: aScanner stop.
	^ element
]

{ #category : 'private' }
XLSXDocument >> endOfAttributesOf: anElement [

	^ anElement attributes isEmpty
		  ifTrue: [ anElement start + 1 + anElement qualifiedName utf8Encoded size ]
		  ifFalse: [ anElement attributes last valueStop + 1 ]
]

{ #category : 'editing' }
XLSXDocument >> insert: aString at: anOffset [

	self replaceFrom: anOffset to: anOffset with: aString
]

{ #category : 'private' }
XLSXDocument >> parse [

	| scanner stack |
	scanner := XLSXXMLScanner on: bytes.
	scanner
		maximumDepth: maximumDepth;
		source: source.
	stack := OrderedCollection new.
	root := nil.
	[ scanner next isNil ] whileFalse: [
			scanner kind = #start ifTrue: [
					| element |
					element := self elementFrom: scanner.
					stack isEmpty
						ifTrue: [ root := element ]
						ifFalse: [ stack last addElement: element ].
					stack addLast: element ].
			scanner kind = #end ifTrue: [
					stack removeLast
						contentStop: scanner start;
						stop: scanner stop ].
			scanner kind = #text ifTrue: [ self addText: scanner text to: stack last ] ]
]

{ #category : 'accessing' }
XLSXDocument >> prefixed: aString [
	"The name of an element as this document writes the names of its format."

	^ root prefix ifNil: [ aString ] ifNotNil: [ :prefix |
			  '{1}:{2}' format: {
					  prefix.
					  aString } ]
]

{ #category : 'editing' }
XLSXDocument >> removeAttribute: aSymbol of: anElement [

	(anElement attributeNamed: aSymbol) ifNotNil: [ :attribute |
		self replaceFrom: (self startOf: attribute) to: attribute valueStop + 1 with: '' ]
]

{ #category : 'editing' }
XLSXDocument >> removeElement: anElement [

	self replaceElement: anElement with: ''
]

{ #category : 'editing' }
XLSXDocument >> replace: aName in: anElement with: aString order: names [
	"Put the XML in the place of the first element with this name, or where the order of the names wants it. An empty string removes the element."

	^ (anElement elementNamed: aName)
		  ifNotNil: [ :old | self replaceElement: old with: aString ]
		  ifNil: [ self add: aString to: anElement before: (names allButFirst: (names indexOf: aName)) ]
]

{ #category : 'editing' }
XLSXDocument >> replaceElement: anElement with: aString [

	self replaceFrom: anElement start to: anElement stop with: aString
]

{ #category : 'editing' }
XLSXDocument >> replaceFrom: startOffset to: stopOffset with: aString [
	"Replace the bytes between two places, counted from 0. The second place is after the last byte."

	self edit: [
			edits add: {
					startOffset.
					stopOffset } -> {
					aString.
					edits size } ]
]

{ #category : 'accessing' }
XLSXDocument >> root [
	^ root
]

{ #category : 'editing' }
XLSXDocument >> setAttribute: aSymbol of: anElement to: anObject [
	"Give the attribute, which has no prefix, another value. Add it when the element does not have it."

	| escaped |
	escaped := XLSXXMLWriter escapedAttribute: anObject asString.
	(anElement attributeNamed: aSymbol)
		ifNotNil: [ :attribute |
		self replaceFrom: attribute valueStart to: attribute valueStop with: (escaped copyReplaceAll: '''' with: '&#39;') ]
		ifNil: [
				self
					insert: (' {1}="{2}"' format: {
								 aSymbol.
								 escaped })
					at: (self endOfAttributesOf: anElement) ]
]

{ #category : 'initialization' }
XLSXDocument >> setBytes: aByteArray limits: aLimits source: aString [

	bytes := aByteArray.
	maximumDepth := aLimits maximumDepth.
	source := aString.
	self parse
]

{ #category : 'editing' }
XLSXDocument >> setText: aString of: anElement [

	| escaped |
	escaped := XLSXXMLWriter escaped: aString.
	anElement isEmptyElement
		ifTrue: [ self add: escaped to: anElement ]
		ifFalse: [ self replaceFrom: anElement contentStart to: anElement contentStop with: escaped ]
]

{ #category : 'accessing' }
XLSXDocument >> source [
	"What the bytes are, such as the name of a part, or nil."

	^ source
]

{ #category : 'accessing' }
XLSXDocument >> sourceOf: anElement [

	^ (bytes copyFrom: anElement start + 1 to: anElement stop) utf8Decoded
]

{ #category : 'private' }
XLSXDocument >> startOf: anAttribute [
	"Where the spaces before the attribute begin. There may be spaces around the equals sign too."

	| index |
	index := anAttribute valueStart - 1.
	[ (bytes at: index) = 61 ] whileFalse: [ index := index - 1 ].
	index := index - 1.
	[ (bytes at: index) <= 32 ] whileTrue: [ index := index - 1 ].
	[ (bytes at: index) > 32 ] whileTrue: [ index := index - 1 ].
	[ (bytes at: index) <= 32 ] whileTrue: [ index := index - 1 ].
	^ index
]
