"
I am a rectangle of cells, such as A1:C3. I may cover whole rows (2:5) or whole columns (A:C).

	area := XLSXArea from: 'A1:C3'.
	area includesRow: 2 column: 3.	""true""
	area numberOfRows	""3""
"
Class {
	#name : 'XLSXArea',
	#superclass : 'Object',
	#instVars : [
		'firstRow',
		'firstColumn',
		'lastRow',
		'lastColumn'
	],
	#category : 'XLSX-Model',
	#package : 'XLSX',
	#tag : 'Model'
}

{ #category : 'instance creation' }
XLSXArea class >> firstRow: top column: left lastRow: bottom column: right [

	^ self new
		  setFirstRow: (top min: bottom)
		  column: (left min: right)
		  lastRow: (top max: bottom)
		  column: (left max: right)
]

{ #category : 'instance creation' }
XLSXArea class >> from: anObject [

	^ anObject asXLSXArea
]

{ #category : 'instance creation' }
XLSXArea class >> from: aString ifInvalid: aBlock [

	| reference |
	reference := XLSXFormulaReference from: aString asString ifInvalid: [ ^ aBlock value ].
	^ reference area
]

{ #category : 'instance creation' }
XLSXArea class >> listFrom: aString [
	"The areas of a list with spaces, such as 'A1:B2 D4'. What is no area is left out."

	^ (aString substrings collect: [ :each | self from: each ifInvalid: [ nil ] ]) reject: [ :each | each isNil ]
]

{ #category : 'comparing' }
XLSXArea >> = anObject [

	^ self species = anObject species and: [ self corners = anObject corners ]
]

{ #category : 'converting' }
XLSXArea >> asAbsoluteString [
	"The area with dollar signs, as a name needs it: $A$1:$C$9."

	^ '${1}${2}:${3}${4}' format: {
			  (XLSXReference nameOfColumn: firstColumn).
			  firstRow.
			  (XLSXReference nameOfColumn: lastColumn).
			  lastRow }
]

{ #category : 'converting' }
XLSXArea >> asString [

	^ self isOneCell
		  ifTrue: [ self first asString ]
		  ifFalse: [
				  '{1}:{2}' format: {
						  self first asString.
						  self last asString } ]
]

{ #category : 'converting' }
XLSXArea >> asXLSXArea [

	^ self
]

{ #category : 'accessing' }
XLSXArea >> corners [

	^ {
		  firstRow.
		  firstColumn.
		  lastRow.
		  lastColumn }
]

{ #category : 'accessing' }
XLSXArea >> first [

	^ XLSXReference row: firstRow column: firstColumn
]

{ #category : 'accessing' }
XLSXArea >> firstColumn [
	^ firstColumn
]

{ #category : 'accessing' }
XLSXArea >> firstRow [
	^ firstRow
]

{ #category : 'converting' }
XLSXArea >> grownByRows: rows columns: columns [
	"The same first cell with more rows and columns, up to the end of the sheet."

	^ self class
		  firstRow: firstRow
		  column: firstColumn
		  lastRow: (lastRow + rows min: XLSXReference maximumRow)
		  column: (lastColumn + columns min: XLSXReference maximumColumn)
]

{ #category : 'comparing' }
XLSXArea >> hash [

	^ self corners hash
]

{ #category : 'testing' }
XLSXArea >> includesArea: anArea [

	^ (self includesRow: anArea firstRow column: anArea firstColumn) and: [
		  self includesRow: anArea lastRow column: anArea lastColumn ]
]

{ #category : 'testing' }
XLSXArea >> includesRow: aRow column: aColumn [

	^ (aRow between: firstRow and: lastRow) and: [ aColumn between: firstColumn and: lastColumn ]
]

{ #category : 'converting' }
XLSXArea >> including: aReference [
	"The smallest area with me and the cell."

	^ self class
		  firstRow: (firstRow min: aReference row)
		  column: (firstColumn min: aReference column)
		  lastRow: (lastRow max: aReference row)
		  column: (lastColumn max: aReference column)
]

{ #category : 'testing' }
XLSXArea >> intersects: anArea [

	^ firstRow <= anArea lastRow and: [
		  anArea firstRow <= lastRow and: [ firstColumn <= anArea lastColumn and: [ anArea firstColumn <= lastColumn ] ] ]
]

{ #category : 'testing' }
XLSXArea >> isOneCell [

	^ firstRow = lastRow and: [ firstColumn = lastColumn ]
]

{ #category : 'accessing' }
XLSXArea >> last [

	^ XLSXReference row: lastRow column: lastColumn
]

{ #category : 'accessing' }
XLSXArea >> lastColumn [
	^ lastColumn
]

{ #category : 'accessing' }
XLSXArea >> lastRow [
	^ lastRow
]

{ #category : 'accessing' }
XLSXArea >> numberOfColumns [

	^ lastColumn - firstColumn + 1
]

{ #category : 'accessing' }
XLSXArea >> numberOfRows [

	^ lastRow - firstRow + 1
]

{ #category : 'printing' }
XLSXArea >> printOn: aStream [

	aStream nextPutAll: self asString
]

{ #category : 'initialization' }
XLSXArea >> setFirstRow: top column: left lastRow: bottom column: right [

	firstRow := top.
	firstColumn := left.
	lastRow := bottom.
	lastColumn := right
]

{ #category : 'converting' }
XLSXArea >> withColumnsFrom: left to: right [
	"The same rows in other columns."

	^ self class
		  firstRow: firstRow
		  column: left
		  lastRow: lastRow
		  column: right
]

{ #category : 'converting' }
XLSXArea >> withRowsFrom: top to: bottom [
	"The same columns in other rows."

	^ self class
		  firstRow: top
		  column: firstColumn
		  lastRow: bottom
		  column: lastColumn
]
