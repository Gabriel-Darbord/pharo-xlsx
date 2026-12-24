"
I find the areas of a sheet that hold a cell, without looking at all of them. I keep the areas of each column by their rows, and the very wide areas apart.

	index := XLSXAreaIndex new.
	index add: (XLSXArea from: 'A1:B9') value: #first.
	index row: 3 column: 2 do: [ :value | value ]
"
Class {
	#name : 'XLSXAreaIndex',
	#superclass : 'Object',
	#instVars : [
		'columns',
		'wide'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'adding' }
XLSXAreaIndex >> add: anArea value: anObject [

	anArea numberOfColumns > self maximumWidth ifTrue: [
			^ wide from: anArea firstRow to: anArea lastRow put: {
					  anArea.
					  anObject } ].
	anArea firstColumn to: anArea lastColumn do: [ :column |
	(columns at: column ifAbsentPut: [ XLSXRowIntervals new ]) from: anArea firstRow to: anArea lastRow put: anObject ]
]

{ #category : 'initialization' }
XLSXAreaIndex >> initialize [

	super initialize.
	columns := Dictionary new.
	wide := XLSXRowIntervals new
]

{ #category : 'enumerating' }
XLSXAreaIndex >> intersecting: anArea do: aBlock [
	"Evaluate the block with the value of each area that shares a cell with this one, maybe more than once."

	anArea isOneCell ifTrue: [ ^ self row: anArea firstRow column: anArea firstColumn do: aBlock ].
	columns keysAndValuesDo: [ :column :intervals |
			(column between: anArea firstColumn and: anArea lastColumn) ifTrue: [
				intervals from: anArea firstRow to: anArea lastRow do: aBlock ] ].
	wide from: anArea firstRow to: anArea lastRow do: [ :each | (each first intersects: anArea) ifTrue: [ aBlock value: each last ] ]
]

{ #category : 'private' }
XLSXAreaIndex >> maximumWidth [
	"An area with more columns is kept once and not for each column."

	^ 64
]

{ #category : 'enumerating' }
XLSXAreaIndex >> row: aRow column: aColumn do: aBlock [
	"Evaluate the block with the value of each area that holds the cell."

	columns at: aColumn ifPresent: [ :intervals | intervals at: aRow do: aBlock ].
	wide at: aRow do: [ :each | (each first includesRow: aRow column: aColumn) ifTrue: [ aBlock value: each last ] ]
]

{ #category : 'accessing' }
XLSXAreaIndex >> valueAtRow: aRow column: aColumn [
	"The value of one area that holds the cell, or nil."

	self row: aRow column: aColumn do: [ :each | ^ each ].
	^ nil
]
