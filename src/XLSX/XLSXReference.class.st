"
I am the address of a cell, such as B2. I do not know the sheet. My rows and columns count from 1.

	reference := XLSXReference from: 'B2'.
	reference row.	""2""
	reference column.	""2""
	XLSXReference row: 3 column: 28	""AB3""
	XLSXReference nameOfColumn: 28	""'AB'""
"
Class {
	#name : 'XLSXReference',
	#superclass : 'Object',
	#instVars : [
		'row',
		'column'
	],
	#category : 'XLSX-Model',
	#package : 'XLSX',
	#tag : 'Model'
}

{ #category : 'columns' }
XLSXReference class >> columnFrom: anObject [
	"The number of the column that a string such as 'AB' or a number means."

	| column |
	column := anObject isString
		          ifTrue: [ self columnNamed: anObject ]
		          ifFalse: [ anObject ].
	(column isInteger and: [ column between: 1 and: self maximumColumn ]) ifFalse: [
		XLSXValueError signal: ('A sheet has no column {1}.' format: { anObject printString }) ].
	^ column
]

{ #category : 'converting' }
XLSXReference class >> columnNamed: aString [
	"The number of a column such as 'AB', or nil."

	(aString size between: 1 and: 3) ifFalse: [ ^ nil ].
	^ (aString inject: 0 into: [ :sum :each |
			   (each asUppercase between: $A and: $Z) ifFalse: [ ^ nil ].
			   sum * 26 + each asUppercase charCode - 64 ]) in: [ :number | number <= self maximumColumn ifTrue: [ number ] ]
]

{ #category : 'instance creation' }
XLSXReference class >> from: anObject [
	"From a string such as 'B2', a point with the column and the row, or a reference."

	^ anObject asXLSXReference
]

{ #category : 'instance creation' }
XLSXReference class >> from: aString ifInvalid: aBlock [
	"The dollar signs of $B$2 are accepted, as a formula has them."

	| corner |
	corner := XLSXFormulaCorner cellFrom: aString asString.
	^ corner ifNil: [ aBlock value ] ifNotNil: [ self basicNew setRow: corner row column: corner column ]
]

{ #category : 'accessing' }
XLSXReference class >> maximumColumn [

	^ 16384
]

{ #category : 'accessing' }
XLSXReference class >> maximumRow [

	^ 1048576
]

{ #category : 'converting' }
XLSXReference class >> nameOfColumn: anInteger [

	| rest letters |
	rest := anInteger.
	letters := OrderedCollection new.
	[ rest > 0 ] whileTrue: [
			letters addFirst: (Character value: 65 + (rest - 1 \\ 26)).
			rest := rest - 1 // 26 ].
	^ String withAll: letters
]

{ #category : 'instance creation' }
XLSXReference class >> row: aRow column: aColumn [

	(aRow between: 1 and: self maximumRow) ifFalse: [
			XLSXEditError signal: ('There is no row {1}: a sheet has the rows 1 to {2}.' format: {
						 aRow.
						 self maximumRow }) ].
	(aColumn between: 1 and: self maximumColumn) ifFalse: [
			XLSXEditError signal: ('There is no column {1}: a sheet has the columns 1 to {2}.' format: {
						 aColumn.
						 self maximumColumn }) ].
	^ self basicNew setRow: aRow column: aColumn
]

{ #category : 'comparing' }
XLSXReference >> = anObject [

	^ self species = anObject species and: [ row = anObject row and: [ column = anObject column ] ]
]

{ #category : 'converting' }
XLSXReference >> asString [

	^ (self class nameOfColumn: column) , row printString
]

{ #category : 'converting' }
XLSXReference >> asXLSXArea [

	^ XLSXArea firstRow: row column: column lastRow: row column: column
]

{ #category : 'converting' }
XLSXReference >> asXLSXReference [

	^ self
]

{ #category : 'accessing' }
XLSXReference >> column [
	^ column
]

{ #category : 'comparing' }
XLSXReference >> hash [

	^ row * 16384 + column
]

{ #category : 'testing' }
XLSXReference >> isBefore: aReference [
	"Whether the file has my cell first: row after row, and from left to right."

	^ row < aReference row or: [ row = aReference row and: [ column < aReference column ] ]
]

{ #category : 'printing' }
XLSXReference >> printOn: aStream [

	aStream nextPutAll: self asString
]

{ #category : 'accessing' }
XLSXReference >> row [
	^ row
]

{ #category : 'initialization' }
XLSXReference >> setRow: aRow column: aColumn [

	row := aRow.
	column := aColumn
]
