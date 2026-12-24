"
I am the styles of a workbook. A cell gives the place of its style, from 0.

	workbook styles at: cell styleIndex
"
Class {
	#name : 'XLSXStyles',
	#superclass : 'Object',
	#instVars : [
		'part',
		'cellFormats',
		'numberFormats',
		'styles'
	],
	#category : 'XLSX-Styles',
	#package : 'XLSX',
	#tag : 'Styles'
}

{ #category : 'instance creation' }
XLSXStyles class >> on: aPart [
	"The part may be nil: then all cells have the first style, which is the usual one."

	^ self new setPart: aPart
]

{ #category : 'accessing' }
XLSXStyles >> at: anIndex [
	"The style that a cell names with this index, from 0. An index that the file does not define gives the usual style, as in Excel."

	| position |
	position := anIndex + 1.
	(position > self cellFormats size and: [ position > 1 ]) ifTrue: [ ^ self at: 0 ].
	[ styles size < position ] whileTrue: [ styles add: nil ].
	^ (styles at: position) ifNil: [
		  styles
			  at: position
			  put: (XLSXStyle new setStyles: self index: anIndex element: (self cellFormats at: position ifAbsent: [ nil ])) ]
]

{ #category : 'private' }
XLSXStyles >> cellFormats [

	^ cellFormats ifNil: [ cellFormats := part ifNil: [ #(  ) ] ifNotNil: [ self document root elementsAt: #cellXfs named: #xf ] ]
]

{ #category : 'accessing' }
XLSXStyles >> document [

	^ part document
]

{ #category : 'accessing' }
XLSXStyles >> numberFormatAt: anInteger [
	"The format with this number. A number without a definition gives the general format."

	^ self numberFormats
		  at: anInteger
		  ifAbsentPut: [ XLSXNumberFormat code: ((XLSXNumberFormat builtInCodeAt: anInteger) ifNil: [ 'General' ]) ]
]

{ #category : 'private' }
XLSXStyles >> numberFormats [

	numberFormats ifNotNil: [ ^ numberFormats ].
	numberFormats := Dictionary new.
	part ifNotNil: [
			(self document root elementsAt: #numFmts named: #numFmt) do: [ :each |
					numberFormats
						at: (each integerAt: #numFmtId)
						put: (XLSXNumberFormat code: (each attributeAt: #formatCode ifAbsent: [ 'General' ])) ] ].
	^ numberFormats
]

{ #category : 'accessing' }
XLSXStyles >> part [
	^ part
]

{ #category : 'initialization' }
XLSXStyles >> reset [

	cellFormats := nil.
	numberFormats := nil.
	styles := OrderedCollection new
]

{ #category : 'initialization' }
XLSXStyles >> setPart: aPart [

	part := aPart.
	self reset
]

{ #category : 'accessing' }
XLSXStyles >> size [

	^ self cellFormats size
]
