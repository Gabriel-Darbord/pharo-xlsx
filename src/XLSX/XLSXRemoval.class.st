"
I take rows or columns away. What comes after them takes their place. An area loses what it had there, and an area with nothing else is lost. The headers of the table columns that go are lost too.

	(XLSXRemoval sheet: sheet axis: XLSXAxis columns first: 2 count: 1) placeOf: 3	""2""
"
Class {
	#name : 'XLSXRemoval',
	#superclass : 'XLSXShift',
	#instVars : [
		'lostHeaders'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'results' }
XLSXRemoval >> applyAfter: aWorkbook [
	"All is done before."

	
]

{ #category : 'results' }
XLSXRemoval >> applyBefore: aWorkbook [
	"The formulas that use a lost cell are known only while the cell is there."

	aWorkbook
		changed: self changedArea in: sheet;
		placesMoved;
		updateResults
]

{ #category : 'accessing' }
XLSXRemoval >> lostHeaders [
	"The names of the tables, each with the headers of its columns that go, all in lower case."

	^ lostHeaders ifNil: [
			  lostHeaders := Dictionary new.
			  sheet tables do: [ :table |
					  | headers |
					  headers := Set new.
					  table columnNames withIndexDo: [ :each :index |
							  | column |
							  column := table area firstColumn + index - 1.
							  (self area: (table area withColumnsFrom: column to: column)) ifNil: [ headers add: each asLowercase ] ].
					  headers ifNotEmpty: [ lostHeaders at: table name asLowercase put: headers ] ].
			  lostHeaders ]
]

{ #category : 'places' }
XLSXRemoval >> placesFrom: aNumber to: anotherNumber [

	| start stop |
	start := aNumber < first
		         ifTrue: [ aNumber ]
		         ifFalse: [ aNumber - count max: first ].
	stop := anotherNumber < first
		        ifTrue: [ anotherNumber ]
		        ifFalse: [ anotherNumber - count max: first - 1 ].
	(anotherNumber = axis maximum and: [ self last < anotherNumber ]) ifTrue: [ stop := anotherNumber ].
	^ start <= stop ifTrue: [
			  {
				  start.
				  stop } ]
]

{ #category : 'accessing' }
XLSXRemoval >> refusal [

	^ (count = 1
		   ifTrue: [ 'The {1} {3} of the sheet {5} was not removed' ]
		   ifFalse: [ 'The {2} {3} to {4} of the sheet {5} were not removed' ]) format: {
			  axis noun.
			  axis nouns.
			  (axis nameOf: first).
			  (axis nameOf: self last).
			  sheet name printString }
]

{ #category : 'testing' }
XLSXRemoval >> splits: anArea [

	^ (self changedArea intersects: anArea) and: [ (self changedArea includesArea: anArea) not ]
]

{ #category : 'formulas' }
XLSXRemoval >> word: aToken in: aSheet [
	"A formula of the table itself may leave out its name, so I look at all tables then."

	| lost |
	(self lostHeaders isEmpty or: [ aToken tableHeaders isEmpty ]) ifTrue: [ ^ aToken ].
	lost := aToken tableName
		        ifEmpty: [ self lostHeaders values flatCollect: [ :each | each ] ]
		        ifNotEmpty: [ :name | self lostHeaders at: name ifAbsent: [ #(  ) ] ].
	^ (aToken tableHeaders includesAny: lost) ifFalse: [ aToken ]
]
