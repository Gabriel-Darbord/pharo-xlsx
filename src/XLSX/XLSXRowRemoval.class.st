"
I take rows away. The rows below go up. An area loses the rows that it had there, and an area with no other rows is lost.
"
Class {
	#name : 'XLSXRowRemoval',
	#superclass : 'XLSXShift',
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'editing' }
XLSXRowRemoval >> applyAfter: aWorkbook [
	"All is done before."

	
]

{ #category : 'editing' }
XLSXRowRemoval >> applyBefore: aWorkbook [
	"The formulas that use a lost cell are known only while the cell is there."

	aWorkbook
		changed: self rows in: sheet;
		placesMoved;
		updateResults
]

{ #category : 'errors' }
XLSXRowRemoval >> refusal [

	^ (count = 1
		   ifTrue: [ 'The row {1} of the sheet {3} was not removed' ]
		   ifFalse: [ 'The rows {1} to {2} of the sheet {3} were not removed' ]) format: {
			  first.
			  self last.
			  sheet name printString }
]

{ #category : 'moving' }
XLSXRowRemoval >> rowsFrom: top to: bottom [

	| start stop |
	start := top < first
		         ifTrue: [ top ]
		         ifFalse: [ top - count max: first ].
	stop := bottom < first
		        ifTrue: [ bottom ]
		        ifFalse: [ bottom - count max: first - 1 ].
	(bottom = XLSXReference maximumRow and: [ self last < bottom ]) ifTrue: [ stop := bottom ].
	^ start <= stop ifTrue: [
			  {
				  start.
				  stop } ]
]

{ #category : 'testing' }
XLSXRowRemoval >> splits: anArea [

	^ (self rows intersects: anArea) and: [ (self rows includesArea: anArea) not ]
]
