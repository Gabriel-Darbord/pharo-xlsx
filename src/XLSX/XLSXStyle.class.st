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
		'numberFormat',
		'sources',
		'derived',
		'baseIndex'
	],
	#category : 'XLSX-Styles',
	#package : 'XLSX',
	#tag : 'Styles'
}

{ #category : 'accessing' }
XLSXStyle >> alignment [
	"The XML of the alignment as an element, or nil."

	sources at: #alignment ifPresent: [ :source | ^ self elementFrom: source ].
	^ element ifNotNil: [ element elementNamed: #alignment ]
]

{ #category : 'accessing' }
XLSXStyle >> baseIndex [
	"The index of the style of the file that I come from."

	^ baseIndex
]

{ #category : 'accessing' }
XLSXStyle >> border [

	^ self partOf: #borders named: #border at: #borderId
]

{ #category : 'accessing' }
XLSXStyle >> borderStyles [

	^ #( thin medium thick hair dotted dashed double dashDot dashDotDot mediumDashed mediumDashDot mediumDashDotDot slantDashDot )
]

{ #category : 'accessing' }
XLSXStyle >> element [
	^ element
]

{ #category : 'private' }
XLSXStyle >> elementFrom: aString [

	^ (XLSXDocument on: aString utf8Encoded) root
]

{ #category : 'private' }
XLSXStyle >> elementNamed: aString for: aColor [

	^ styles emptyElement: aString attributes: (' rgb="FF{1}"' format: { aColor asHexString })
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

{ #category : 'initialization' }
XLSXStyle >> index: anInteger [

	index := anInteger
]

{ #category : 'private' }
XLSXStyle >> integerAt: aSymbol [

	^ element ifNil: [ 0 ] ifNotNil: [ element integerAt: aSymbol ifAbsent: [ 0 ] ]
]

{ #category : 'accessing' }
XLSXStyle >> numberFormat [

	^ numberFormat ifNil: [
			  numberFormat := sources
				                  at: #numberFormat
				                  ifPresent: [ :code | XLSXNumberFormat code: code ]
				                  ifAbsent: [ styles numberFormatAt: (self integerAt: #numFmtId) ] ]
]

{ #category : 'private' }
XLSXStyle >> partOf: aList named: aName at: anAttribute [

	sources at: aName ifPresent: [ :source | ^ self elementFrom: source ].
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
XLSXStyle >> setBase: aStyle change: aSymbol to: aString [
	"I am like the style, except for one thing. I have no index until a cell uses me."

	styles := aStyle styles.
	baseIndex := aStyle baseIndex.
	element := aStyle element.
	sources := aStyle sources copy
		           at: aSymbol put: aString;
		           yourself
]

{ #category : 'initialization' }
XLSXStyle >> setStyles: aStyles index: anInteger element: anElement [

	styles := aStyles.
	index := baseIndex := anInteger.
	element := anElement.
	sources := Dictionary new
]

{ #category : 'private' }
XLSXStyle >> sourceOf: aSymbol in: aList at: anAttribute [

	^ sources at: aSymbol ifAbsent: [ styles sourceAt: (self integerAt: anAttribute) in: aList named: aSymbol ]
]

{ #category : 'accessing' }
XLSXStyle >> sources [
	"What is different from my element: the XML of a #font, a #fill, a #border or an #alignment, and the code of a #numberFormat."

	^ sources
]

{ #category : 'accessing' }
XLSXStyle >> styles [
	^ styles
]

{ #category : 'private' }
XLSXStyle >> with: aSymbol as: aString [
	"The same change gives the same style, so that the cells share it."

	derived ifNil: [ derived := Dictionary new ].
	^ derived at: aSymbol -> aString ifAbsentPut: [ self class new setBase: self change: aSymbol to: aString ]
]

{ #category : 'private' }
XLSXStyle >> withAlignment: aSymbol as: anObject [

	| document |
	document := XLSXDocument on: (sources at: #alignment ifAbsent: [ styles sourceOfAlignment: element ]) utf8Encoded.
	document setAttribute: aSymbol of: document root to: anObject.
	^ self with: #alignment as: document bytes utf8Decoded
]

{ #category : 'private' }
XLSXStyle >> withAlignment: anAttribute as: aSymbol from: symbols [

	(symbols includes: aSymbol) ifFalse: [
			XLSXValueError signal: ('There is no alignment {1}. The alignments are: {2}.' format: {
						 aSymbol printString.
						 (' ' join: symbols) }) ].
	^ self withAlignment: anAttribute as: aSymbol
]

{ #category : 'deriving' }
XLSXStyle >> withBold [

	^ self withFontElement: #b as: (styles emptyElement: 'b' attributes: '')
]

{ #category : 'deriving' }
XLSXStyle >> withBorder: aSymbol [
	"The same line on the four sides: #thin, #medium, #thick, #dashed, #double or another word of the format."

	^ self withBorder: aSymbol color: Color black
]

{ #category : 'deriving' }
XLSXStyle >> withBorder: aSymbol color: aColor [

	(self borderStyles includes: aSymbol) ifFalse: [
			XLSXValueError signal: ('There is no border {1}. The borders are: {2}.' format: {
						 aSymbol printString.
						 (' ' join: self borderStyles) }) ].
	^ self with: #border as: (String streamContents: [ :stream |
				   stream nextPutAll: ('<{1}>' format: { (styles prefixed: 'border') }).
				   #( 'left' 'right' 'top' 'bottom' ) do: [ :side |
						   stream nextPutAll: ('<{1} style="{2}">{3}</{1}>' format: {
									    (styles prefixed: side).
									    aSymbol.
									    (self elementNamed: 'color' for: aColor) }) ].
				   stream nextPutAll: ('</{1}>' format: { (styles prefixed: 'border') }) ])
]

{ #category : 'deriving' }
XLSXStyle >> withFillColor: aColor [
	"One color behind the value. In a cell, Excel calls it the foreground of a solid pattern."

	^ self with: #fill as: ('<{1}><{2} patternType="solid">{3}</{2}></{1}>' format: {
				   (styles prefixed: 'fill').
				   (styles prefixed: 'patternFill').
				   (self elementNamed: 'fgColor' for: aColor) })
]

{ #category : 'deriving' }
XLSXStyle >> withFontColor: aColor [

	^ self withFontElement: #color as: (self elementNamed: 'color' for: aColor)
]

{ #category : 'private' }
XLSXStyle >> withFontElement: aName as: aString [
	"Put the XML of one element, such as b for bold, in the font."

	| document |
	document := XLSXDocument on: (self sourceOf: #font in: #fonts at: #fontId) utf8Encoded.
	document
		replace: aName
		in: document root
		with: aString
		order: #( b i strike condense extend outline shadow u vertAlign sz color name family charset scheme ).
	^ self with: #font as: document bytes utf8Decoded
]

{ #category : 'deriving' }
XLSXStyle >> withFontName: aString [

	| base |
	base := self
		        withFontElement: #name
		        as: (styles emptyElement: 'name' attributes: (' val="{1}"' format: { (XLSXXMLWriter escapedAttribute: aString) })).
	^ base withFontElement: #scheme as: ''
]

{ #category : 'deriving' }
XLSXStyle >> withFontSize: aNumber [
	"The size in points."

	(aNumber between: 1 and: 409) ifFalse: [ XLSXValueError signal: 'The size of a font is a number of points from 1 to 409.' ].
	^ self withFontElement: #sz as: (styles emptyElement: 'sz' attributes: (' val="{1}"' format: { aNumber printString }))
]

{ #category : 'deriving' }
XLSXStyle >> withHorizontalAlignment: aSymbol [

	^ self withAlignment: #horizontal as: aSymbol from: #( general left center right fill justify centerContinuous distributed )
]

{ #category : 'deriving' }
XLSXStyle >> withItalic [

	^ self withFontElement: #i as: (styles emptyElement: 'i' attributes: '')
]

{ #category : 'deriving' }
XLSXStyle >> withNumberFormat: aString [
	"The code of the format, such as '0.00' or 'yyyy-mm-dd'."

	aString ifEmpty: [ XLSXValueError signal: 'The code of a number format cannot be empty.' ].
	aString size > 255 ifTrue: [ XLSXValueError signal: 'The code of a number format has at most 255 characters.' ].
	^ self with: #numberFormat as: aString
]

{ #category : 'deriving' }
XLSXStyle >> withUnderline [

	^ self withFontElement: #u as: (styles emptyElement: 'u' attributes: '')
]

{ #category : 'deriving' }
XLSXStyle >> withVerticalAlignment: aSymbol [

	^ self withAlignment: #vertical as: aSymbol from: #( top center bottom justify distributed )
]

{ #category : 'deriving' }
XLSXStyle >> withWrappedText [
	"A long text takes several lines in the cell."

	^ self withAlignment: #wrapText as: 1
]
