"
I know the widths of the columns of a sheet. The file groups the columns that are the same, so I divide a group when one of its columns changes.

	(XLSXColumns of: sheet) widthOf: 2 put: 20
"
Class {
	#name : 'XLSXColumns',
	#superclass : 'XLSXSheetPart',
	#category : 'XLSX-Layout',
	#package : 'XLSX',
	#tag : 'Layout'
}

{ #category : 'private' }
XLSXColumns >> add: aColumn width: aNumber [
	"The columns have to be in their order."

	| source |
	source := '<{1} min="{2}" max="{2}" width="{3}" customWidth="1"/>' format: {
			          (self prefixed: 'col').
			          aColumn.
			          (self printed: aNumber) }.
	(self frame root elementNamed: #cols)
		ifNil: [
				sheet
					addToFrame: ('<{1}>{2}</{1}>' format: {
								 (self prefixed: 'cols').
								 source })
					named: #cols ]
		ifNotNil: [ :list |
				list elements
					detect: [ :each | (each integerAt: #min ifAbsent: [ 0 ]) > aColumn ]
					ifFound: [ :next | self frame insert: source at: next start ]
					ifNone: [ self frame add: source to: list ] ]
]

{ #category : 'private' }
XLSXColumns >> copyOf: anElement with: attributes [

	| document |
	document := XLSXDocument on: (self frame sourceOf: anElement) utf8Encoded.
	document edit: [ attributes do: [ :each | document setAttribute: each key of: document root to: each value ] ].
	^ document bytes utf8Decoded
]

{ #category : 'private' }
XLSXColumns >> divide: anElement at: aColumn width: aNumber [
	"The XML of the group in one to three parts. All keep the other attributes, such as the style."

	| first last |
	first := anElement integerAt: #min.
	last := anElement integerAt: #max.
	^ String streamContents: [ :stream |
			  first < aColumn ifTrue: [
					  stream nextPutAll: (self copyOf: anElement with: {
								   (#min -> first).
								   (#max -> (aColumn - 1)) }) ].
			  stream nextPutAll: (self copyOf: anElement with: {
						   (#min -> aColumn).
						   (#max -> aColumn).
						   (#width -> (self printed: aNumber)).
						   (#customWidth -> 1) }).
			  last > aColumn ifTrue: [
					  stream nextPutAll: (self copyOf: anElement with: {
								   (#min -> (aColumn + 1)).
								   (#max -> last) }) ] ]
]

{ #category : 'accessing' }
XLSXColumns >> elements [

	^ self frame root elementsAt: #cols named: #col
]

{ #category : 'private' }
XLSXColumns >> is: anElement at: aColumn [

	^ aColumn between: (anElement integerAt: #min ifAbsent: [ 0 ]) and: (anElement integerAt: #max ifAbsent: [ 0 ])
]

{ #category : 'private' }
XLSXColumns >> printed: aNumber [

	^ (aNumber isInteger
		   ifTrue: [ aNumber ]
		   ifFalse: [ aNumber asFloat ]) printString
]

{ #category : 'accessing' }
XLSXColumns >> widthOf: aColumn [
	"The width in characters, or nil when the file does not say it."

	^ self elements
		  detect: [ :each | self is: each at: aColumn ]
		  ifFound: [ :each | (each attributeAt: #width) ifNotNil: [ :width | XLSXNumberParser numberFrom: width ] ]
		  ifNone: [ nil ]
]

{ #category : 'accessing' }
XLSXColumns >> widthOf: aColumn put: aNumber [

	(aNumber isNumber and: [ aNumber between: 0 and: 255 ]) ifFalse: [
			XLSXValueError signal:
				('A column cannot have the width {1}. The width is a number of characters, from 0 to 255.' format: { aNumber printString }) ].
	(aColumn between: 1 and: XLSXReference maximumColumn) ifFalse: [
		XLSXValueError signal: ('A sheet has no column {1}.' format: { aColumn }) ].
	self change: [
			self elements
				detect: [ :each | self is: each at: aColumn ]
				ifFound: [ :each | self frame replaceElement: each with: (self divide: each at: aColumn width: aNumber) ]
				ifNone: [ self add: aColumn width: aNumber ] ]
]
