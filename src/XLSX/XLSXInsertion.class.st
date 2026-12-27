"
I put empty rows or columns before another one. What was there and after it goes further. An area that begins before and ends after grows.

	(XLSXInsertion sheet: sheet axis: XLSXAxis rows first: 5 count: 2) area: (XLSXArea from: 'A1:B9')	""A1:B11""
"
Class {
	#name : 'XLSXInsertion',
	#superclass : 'XLSXShift',
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'results' }
XLSXInsertion >> applyAfter: aWorkbook [
	"A formula that covers the new cells, such as one that counts rows, may have another result."

	aWorkbook
		placesMoved;
		changed: self changedArea in: sheet
]

{ #category : 'results' }
XLSXInsertion >> applyBefore: aWorkbook [
	"No cell is lost, so all formulas keep their cells."

	
]

{ #category : 'places' }
XLSXInsertion >> placesFrom: aNumber to: anotherNumber [

	| start stop maximum |
	maximum := axis maximum.
	start := aNumber.
	stop := anotherNumber.
	(stop >= first and: [ stop < maximum ]) ifTrue: [ stop := stop + count min: maximum ].
	(start >= first and: [ start > 1 or: [ anotherNumber < maximum ] ]) ifTrue: [ start := start + count ].
	^ start <= maximum ifTrue: [
			  {
				  start.
				  stop } ]
]

{ #category : 'planning' }
XLSXInsertion >> planColumnsOf: aTableShift [

	aTableShift addColumns: count before: first
]

{ #category : 'testing' }
XLSXInsertion >> pushesOut: aNumber [

	^ aNumber >= first and: [ aNumber + count > axis maximum ]
]

{ #category : 'accessing' }
XLSXInsertion >> refusal [

	^ 'No {1} was added before the {1} {2} of the sheet {3}' format: {
			  axis noun.
			  (axis nameOf: first).
			  sheet name printString }
]

{ #category : 'testing' }
XLSXInsertion >> splits: anArea [

	^ first > (axis firstOf: anArea) and: [ first <= (axis lastOf: anArea) ]
]
