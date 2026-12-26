"
I am one end of a reference in a formula. My row is nil in A:C, and my column is nil in 2:5. A dollar sign fixes a row or a column: copying the formula does not change it.
"
Class {
	#name : 'XLSXFormulaCorner',
	#superclass : 'Object',
	#instVars : [
		'column',
		'row',
		'columnIsFixed',
		'rowIsFixed'
	],
	#category : 'XLSX-Formulas',
	#package : 'XLSX',
	#tag : 'Formulas'
}

{ #category : 'instance creation' }
XLSXFormulaCorner class >> cellFrom: aString [
	"From B2 or $B$2, or nil."

	^ (self from: aString) ifNotNil: [ :corner | corner isCell ifTrue: [ corner ] ]
]

{ #category : 'instance creation' }
XLSXFormulaCorner class >> from: aString [
	"From B2, $B$2, B or 2, or nil. The dollar signs are kept."

	| index stop columnIsFixed rowIsFixed column row |
	stop := aString size.
	index := 1.
	columnIsFixed := rowIsFixed := false.
	(index <= stop and: [ (aString at: index) = $$ ]) ifTrue: [
			columnIsFixed := true.
			index := index + 1 ].
	[ index <= stop and: [ self isLetter: (aString at: index) ] ] whileTrue: [
			column := (column ifNil: [ 0 ]) * 26 + ((aString at: index) charCode bitAnd: 31).
			column > XLSXReference maximumColumn ifTrue: [ ^ nil ].
			index := index + 1 ].
	column
		ifNil: [
				rowIsFixed := columnIsFixed.
				columnIsFixed := false ]
		ifNotNil: [
				(index <= stop and: [ (aString at: index) = $$ ]) ifTrue: [
						rowIsFixed := true.
						index := index + 1.
						index > stop ifTrue: [ ^ nil ] ] ].
	index <= stop ifTrue: [
			row := self rowIn: aString from: index.
			row ifNil: [ ^ nil ] ].
	(column isNil and: [ row isNil ]) ifTrue: [ ^ nil ].
	^ self new
		  setColumn: column
		  isFixed: columnIsFixed
		  row: row
		  isFixed: rowIsFixed
]

{ #category : 'private' }
XLSXFormulaCorner class >> isLetter: aCharacter [

	^ (aCharacter between: $A and: $Z) or: [ aCharacter between: $a and: $z ]
]

{ #category : 'private' }
XLSXFormulaCorner class >> rowIn: aString from: start [

	| row |
	row := 0.
	start to: aString size do: [ :index |
			| digit |
			digit := (aString at: index) charCode - 48.
			(digit between: 0 and: 9) ifFalse: [ ^ nil ].
			row := row * 10 + digit.
			row > XLSXReference maximumRow ifTrue: [ ^ nil ] ].
	^ (row > 0 and: [ (aString at: start) ~= $0 ]) ifTrue: [ row ]
]

{ #category : 'converting' }
XLSXFormulaCorner >> asString [

	^ String streamContents: [ :stream |
			  column ifNotNil: [
					  columnIsFixed ifTrue: [ stream nextPut: $$ ].
					  stream nextPutAll: (XLSXReference nameOfColumn: column) ].
			  row ifNotNil: [
					  rowIsFixed ifTrue: [ stream nextPut: $$ ].
					  stream print: row ] ]
]

{ #category : 'accessing' }
XLSXFormulaCorner >> column [
	^ column
]

{ #category : 'accessing' }
XLSXFormulaCorner >> columnIsFixed [
	^ columnIsFixed
]

{ #category : 'testing' }
XLSXFormulaCorner >> isCell [

	^ row isNotNil and: [ column isNotNil ]
]

{ #category : 'testing' }
XLSXFormulaCorner >> isRelative [
	"Whether my row or my column has no dollar sign."

	^ (row isNotNil and: [ rowIsFixed not ]) or: [ column isNotNil and: [ columnIsFixed not ] ]
]

{ #category : 'copying' }
XLSXFormulaCorner >> movedByRows: rows columns: columns [
	"As copying a formula does. A place outside the sheet comes back on the other side, as in Excel."

	^ self class new
		  setColumn: ((column isNil or: [ columnIsFixed ])
				   ifTrue: [ column ]
				   ifFalse: [ column - 1 + columns \\ XLSXReference maximumColumn + 1 ])
		  isFixed: columnIsFixed
		  row: ((row isNil or: [ rowIsFixed ])
				   ifTrue: [ row ]
				   ifFalse: [ row - 1 + rows \\ XLSXReference maximumRow + 1 ])
		  isFixed: rowIsFixed
]

{ #category : 'printing' }
XLSXFormulaCorner >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		nextPutAll: self asString;
		nextPut: $)
]

{ #category : 'accessing' }
XLSXFormulaCorner >> row [
	^ row
]

{ #category : 'accessing' }
XLSXFormulaCorner >> rowIsFixed [
	^ rowIsFixed
]

{ #category : 'initialization' }
XLSXFormulaCorner >> setColumn: aColumn isFixed: aBoolean row: aRow isFixed: anotherBoolean [

	column := aColumn.
	columnIsFixed := aBoolean.
	row := aRow.
	rowIsFixed := anotherBoolean
]

{ #category : 'converting' }
XLSXFormulaCorner >> withColumn: aColumn [

	^ self class new
		  setColumn: aColumn
		  isFixed: columnIsFixed
		  row: row
		  isFixed: rowIsFixed
]

{ #category : 'converting' }
XLSXFormulaCorner >> withRow: aRow [

	^ self class new
		  setColumn: column
		  isFixed: columnIsFixed
		  row: aRow
		  isFixed: rowIsFixed
]
