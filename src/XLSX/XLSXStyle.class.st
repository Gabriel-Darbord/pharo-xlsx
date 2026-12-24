"
I say how a cell looks: its number format, its font, its fill, its borders and its alignment.

	cell style numberFormat isDate.
	cell style font	""the XML of the font, as an element""
"
Class {
	#name : 'XLSXStyle',
	#superclass : 'Object',
	#instVars : [
		'styles',
		'index',
		'element',
		'numberFormat'
	],
	#category : 'XLSX-Styles',
	#package : 'XLSX',
	#tag : 'Styles'
}

{ #category : 'accessing' }
XLSXStyle >> alignment [

	^ element ifNotNil: [ element elementNamed: #alignment ]
]

{ #category : 'accessing' }
XLSXStyle >> border [

	^ self partOf: #borders named: #border at: #borderId
]

{ #category : 'accessing' }
XLSXStyle >> element [
	^ element
]

{ #category : 'accessing' }
XLSXStyle >> fill [

	^ self partOf: #fills named: #fill at: #fillId
]

{ #category : 'accessing' }
XLSXStyle >> font [
	"The XML of the font as an element, or nil."

	^ self partOf: #fonts named: #font at: #fontId
]

{ #category : 'accessing' }
XLSXStyle >> index [
	^ index
]

{ #category : 'private' }
XLSXStyle >> integerAt: aSymbol [

	^ element ifNil: [ 0 ] ifNotNil: [ element integerAt: aSymbol ifAbsent: [ 0 ] ]
]

{ #category : 'accessing' }
XLSXStyle >> numberFormat [

	^ numberFormat ifNil: [ numberFormat := styles numberFormatAt: (self integerAt: #numFmtId) ]
]

{ #category : 'private' }
XLSXStyle >> partOf: aList named: aName at: anAttribute [

	element ifNil: [ ^ nil ].
	^ (styles document root elementsAt: aList named: aName) at: (self integerAt: anAttribute) + 1 ifAbsent: [ nil ]
]

{ #category : 'printing' }
XLSXStyle >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: index;
		space;
		print: self numberFormat code;
		nextPut: $)
]

{ #category : 'initialization' }
XLSXStyle >> setStyles: aStyles index: anInteger element: anElement [

	styles := aStyles.
	index := anInteger.
	element := anElement
]

{ #category : 'accessing' }
XLSXStyle >> styles [
	^ styles
]
