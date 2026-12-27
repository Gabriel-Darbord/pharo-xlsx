"
I say what each part of a package is. I read and edit the part [Content_Types].xml.

	package contentTypes typeOf: 'xl/workbook.xml'
"
Class {
	#name : 'XLSXContentTypes',
	#superclass : 'Object',
	#instVars : [
		'part',
		'overrides',
		'overridesRoot'
	],
	#category : 'XLSX-Package',
	#package : 'XLSX',
	#tag : 'Package'
}

{ #category : 'instance creation' }
XLSXContentTypes class >> on: aPackage [

	^ self new setPackage: aPackage
]

{ #category : 'accessing' }
XLSXContentTypes class >> partName [

	^ '[Content_Types].xml'
]

{ #category : 'private' }
XLSXContentTypes >> defaultFor: aPartName [

	| extension |
	extension := aPartName copyAfterLast: $..
	^ (self document root elementsNamed: #Default)
		  detect: [ :each | (each attributeAt: #Extension ifAbsent: [ '' ]) sameAs: extension ]
		  ifNone: [ nil ]
]

{ #category : 'private' }
XLSXContentTypes >> document [

	^ (part partNamed: self class partName) document
]

{ #category : 'private' }
XLSXContentTypes >> overrideFor: aPartName [

	^ self overrides at: ('/' , aPartName) asLowercase ifAbsent: [ nil ]
]

{ #category : 'private' }
XLSXContentTypes >> overrides [
	"The elements by the name of their part, in lowercase. The document has another root after each edit. The first element for a part counts."

	| root |
	root := self document root.
	overridesRoot == root ifTrue: [ ^ overrides ].
	overrides := Dictionary new.
	(root elementsNamed: #Override) do: [ :each |
		overrides at: (each attributeAt: #PartName ifAbsent: [ '' ]) urlDecoded asLowercase ifAbsentPut: [ each ] ].
	overridesRoot := root.
	^ overrides
]

{ #category : 'editing' }
XLSXContentTypes >> removeTypeOf: aPartName [

	(self overrideFor: aPartName) ifNotNil: [ :element | self document removeElement: element ]
]

{ #category : 'initialization' }
XLSXContentTypes >> setPackage: aPackage [

	part := aPackage
]

{ #category : 'editing' }
XLSXContentTypes >> setTypeOf: aPartName to: aString [

	| document |
	(self typeOf: aPartName) = aString ifTrue: [ ^ self ].
	self removeTypeOf: aPartName.
	document := self document.
	document
		add: ('<{1} PartName="/{2}" ContentType="{3}"/>' format: {
					 (document prefixed: 'Override').
					 (XLSXXMLWriter escapedAttribute: aPartName).
					 aString })
		to: document root
]

{ #category : 'accessing' }
XLSXContentTypes >> typeOf: aPartName [
	"The content type of the part, or nil when the package does not give one."

	(self overrideFor: aPartName) ifNotNil: [ :element | ^ element attributeAt: #ContentType ].
	^ (self defaultFor: aPartName) ifNotNil: [ :element | element attributeAt: #ContentType ]
]
