"
I am one of the two directions of a sheet: its rows or its columns. A change of the places of cells asks me which of the two numbers of an address it concerns, so the same code moves rows and columns.

	XLSXAxis columns firstOf: (XLSXArea from: 'B2:D9').	""2""
	XLSXAxis columns nameOf: 28	""'AB'""
"
Class {
	#name : 'XLSXAxis',
	#superclass : 'Object',
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'instance creation' }
XLSXAxis class >> columns [

	^ XLSXColumnAxis new
]

{ #category : 'testing' }
XLSXAxis class >> isAbstract [

	^ self == XLSXAxis
]

{ #category : 'instance creation' }
XLSXAxis class >> rows [

	^ XLSXRowAxis new
]

{ #category : 'accessing' }
XLSXAxis >> across [
	"The other direction."

	^ self subclassResponsibility
]

{ #category : 'areas' }
XLSXAxis >> area: anArea from: aNumber to: anotherNumber [
	"The area with other ends in my direction."

	^ self subclassResponsibility
]

{ #category : 'names of the format' }
XLSXAxis >> breaksName [
	"The element with the places where the page ends."

	^ self subclassResponsibility
]

{ #category : 'planning' }
XLSXAxis >> checkRoomFor: aShift in: aPlan [
	"Refuse to push a cell out of the sheet."

	self subclassResponsibility
]

{ #category : 'formulas' }
XLSXAxis >> copy: aToken by: aNumber [
	"The word as copying its formula so far in my direction writes it."

	^ self subclassResponsibility
]

{ #category : 'formulas' }
XLSXAxis >> corner: aCorner at: aNumber [
	"The end of a reference with another number and the same dollar signs."

	^ self subclassResponsibility
]

{ #category : 'names of the format' }
XLSXAxis >> drawingNumberName [
	"The element of an anchor with the number, from 0."

	^ self subclassResponsibility
]

{ #category : 'names of the format' }
XLSXAxis >> drawingOffsetName [
	"The element of an anchor with the distance to the start of the row or the column."

	^ self subclassResponsibility
]

{ #category : 'areas' }
XLSXAxis >> firstOf: anArea [

	^ self subclassResponsibility
]

{ #category : 'formulas' }
XLSXAxis >> isFixedIn: aCorner [
	"Whether a dollar sign is before the number."

	^ self subclassResponsibility
]

{ #category : 'formulas' }
XLSXAxis >> isRelative: aReference [
	"Whether copying a formula in my direction changes the reference."

	^ aReference corners anySatisfy: [ :each | (self numberOf: each) isNotNil and: [ (self isFixedIn: each) not ] ]
]

{ #category : 'areas' }
XLSXAxis >> lastOf: anArea [

	^ self subclassResponsibility
]

{ #category : 'planning' }
XLSXAxis >> loses: anElement in: aMarkupShift [
	"Plan the new place of the widths that the element gives to some columns. Answer whether they are lost."

	^ self subclassResponsibility
]

{ #category : 'accessing' }
XLSXAxis >> maximum [
	"The last number that a sheet has."

	^ self subclassResponsibility
]

{ #category : 'places' }
XLSXAxis >> move: aReference to: aNumber [
	"The address with another number."

	^ self subclassResponsibility
]

{ #category : 'moving' }
XLSXAxis >> moveCellsOf: aSheet by: aShift [
	"Give the cells of the sheet their new places."

	self subclassResponsibility
]

{ #category : 'accessing' }
XLSXAxis >> nameOf: aNumber [
	"The number as a user of Excel reads it."

	^ self subclassResponsibility
]

{ #category : 'accessing' }
XLSXAxis >> noun [
	"For the messages."

	^ self subclassResponsibility
]

{ #category : 'accessing' }
XLSXAxis >> nouns [

	^ self noun , 's'
]

{ #category : 'places' }
XLSXAxis >> numberOf: aPlace [
	"The number of a cell, of its address or of a corner in a formula. It is nil when a corner has none, as the row of A:C."

	^ self subclassResponsibility
]

{ #category : 'names of the format' }
XLSXAxis >> oldAnchorIndexes [
	"Where the list of an older drawing has the two numbers."

	^ self subclassResponsibility
]

{ #category : 'names of the format' }
XLSXAxis >> oldNumberName [
	"The element of an older drawing with the number of the cell of a comment, from 0."

	^ self subclassResponsibility
]

{ #category : 'names of the format' }
XLSXAxis >> paneBefore: aString [
	"The name of the pane that is left when nothing stays on the screen any more in my direction."

	^ self subclassResponsibility
]

{ #category : 'names of the format' }
XLSXAxis >> panesAfter [
	"The names of the panes that come after the rows or the columns that stay on the screen."

	^ self subclassResponsibility
]

{ #category : 'planning' }
XLSXAxis >> planFilter: anElement with: aMarkupShift [

	self subclassResponsibility
]

{ #category : 'planning' }
XLSXAxis >> planTable: aTable in: aPlan [

	self subclassResponsibility
]

{ #category : 'areas' }
XLSXAxis >> sizeOf: anArea [

	^ (self lastOf: anArea) - (self firstOf: anArea) + 1
]

{ #category : 'names of the format' }
XLSXAxis >> splitName [
	"The attribute of a pane that counts what stays on the screen."

	^ self subclassResponsibility
]

{ #category : 'areas' }
XLSXAxis >> stripeFrom: aNumber to: anotherNumber [
	"The area that crosses the whole sheet between the two numbers."

	^ self
		  area: (XLSXArea
				   firstRow: 1
				   column: 1
				   lastRow: XLSXReference maximumRow
				   column: XLSXReference maximumColumn)
		  from: aNumber
		  to: anotherNumber
]

{ #category : 'planning' }
XLSXAxis >> wholeOfReport: aLocation area: anArea [
	"The area of a pivot table with the filters of its page, which are above it. The element says how many there are."

	^ self subclassResponsibility
]
