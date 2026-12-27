Class {
	#name : 'XLSXCoverIndexTest',
	#superclass : 'XLSXTestCase',
	#category : 'XLSX-Tests-Editing',
	#package : 'XLSX-Tests',
	#tag : 'Editing'
}

{ #category : 'private' }
XLSXCoverIndexTest >> areaFrom: aRandom rows: rows columns: columns [

	| row column |
	row := aRandom nextInteger: rows.
	column := aRandom nextInteger: columns.
	^ XLSXArea
		  firstRow: row
		  column: column
		  lastRow: (aRandom nextInteger: rows)
		  column: (aRandom nextInteger: columns)
]

{ #category : 'private' }
XLSXCoverIndexTest >> checkAreasWith: aRandom rows: rows columns: columns [
	"Compare the index with a look at all the areas."

	| index areas |
	index := XLSXCoverIndex new.
	areas := OrderedCollection new.
	5 timesRepeat: [
			areas add: (self areaFrom: aRandom rows: rows columns: columns).
			index add: areas last value: areas last.
			10 timesRepeat: [
					| row column found |
					row := aRandom nextInteger: rows.
					column := aRandom nextInteger: columns.
					found := index valueAtRow: row column: column.
					self assert: found isNil equals: (areas noneSatisfy: [ :each | each includesRow: row column: column ]).
					found ifNotNil: [ self assert: (found includesRow: row column: column) ] ] ]
]

{ #category : 'tests' }
XLSXCoverIndexTest >> testCorners [

	| index |
	index := XLSXCoverIndex new.
	self assert: (index valueAtRow: 1 column: 1) isNil.
	index add: (XLSXArea from: 'B2:XFD1048576') value: #all.
	self assert: (index valueAtRow: 2 column: 2) equals: #all.
	self assert: (index valueAtRow: XLSXReference maximumRow column: XLSXReference maximumColumn) equals: #all.
	self assert: (index valueAtRow: 1 column: 2) isNil.
	self assert: (index valueAtRow: 2 column: 1) isNil
]

{ #category : 'tests' }
XLSXCoverIndexTest >> testFindsAnAreaOfRandomSheets [

	| random |
	random := Random seed: 11.
	200 timesRepeat: [
			self checkAreasWith: random rows: 8 columns: 6.
			self checkAreasWith: random rows: 100 columns: 100.
			self checkAreasWith: random rows: XLSXReference maximumRow columns: XLSXReference maximumColumn ]
]

{ #category : 'tests' }
XLSXCoverIndexTest >> testShortAreaInALongOne [
	"The area that starts last before the row is not the one that holds it."

	| index |
	index := XLSXCoverIndex new.
	index add: (XLSXArea from: 'A1:A100') value: #long.
	index add: (XLSXArea from: 'A10:A12') value: #short.
	self assert: (index valueAtRow: 50 column: 1) equals: #long.
	self assert: (index valueAtRow: 101 column: 1) isNil
]
