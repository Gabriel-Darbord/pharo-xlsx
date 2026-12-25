"
I lead from a part to another one, or to an address outside the package.

	relationship type.	""'hyperlink', the last word of the whole type""
	relationship target.	""'https://pharo.org'""
	relationship part.	""the part that I lead to, or nil""
"
Class {
	#name : 'XLSXRelationship',
	#superclass : 'Object',
	#instVars : [
		'id',
		'type',
		'target',
		'isExternal',
		'source'
	],
	#category : 'XLSX-Package',
	#package : 'XLSX',
	#tag : 'Package'
}

{ #category : 'accessing' }
XLSXRelationship >> id [
	^ id
]

{ #category : 'accessing' }
XLSXRelationship >> isExternal [
	^ isExternal
]

{ #category : 'testing' }
XLSXRelationship >> isStrict [

	^ type beginsWith: 'http://purl.oclc.org/'
]

{ #category : 'accessing' }
XLSXRelationship >> part [

	isExternal ifTrue: [ ^ nil ].
	^ source package partNamed: self partName
]

{ #category : 'accessing' }
XLSXRelationship >> partName [
	"The name of the part that I lead to. My target starts from the folder of my source, unless it begins with a slash."

	| path steps |
	path := ([ target urlDecoded ]
		         on: Error
		         do: [ target ]) copyReplaceAll: '\' with: '/'.
	path := path copyUpTo: $#.
	(path beginsWith: '/') ifFalse: [ path := source folder , path ].
	steps := OrderedCollection new.
	(path splitOn: $/) do: [ :each |
			(each = '..' and: [ steps isNotEmpty ])
				ifTrue: [ steps removeLast ]
				ifFalse: [ (#( '' '.' '..' ) includes: each) ifFalse: [ steps add: each ] ] ].
	^ '/' join: steps
]

{ #category : 'initialization' }
XLSXRelationship >> setElement: anElement source: aPart [

	source := aPart.
	id := anElement attributeAt: #Id ifAbsent: [ '' ].
	type := anElement attributeAt: #Type ifAbsent: [ '' ].
	target := anElement attributeAt: #Target ifAbsent: [ '' ].
	isExternal := (anElement attributeAt: #TargetMode) = 'External'
]

{ #category : 'accessing' }
XLSXRelationship >> source [
	^ source
]

{ #category : 'accessing' }
XLSXRelationship >> target [
	^ target
]

{ #category : 'accessing' }
XLSXRelationship >> type [
	"The last word of my type, which is the same in the strict and in the usual variant of the format."

	^ type copyAfterLast: $/
]

{ #category : 'accessing' }
XLSXRelationship >> wholeType [

	^ type
]
