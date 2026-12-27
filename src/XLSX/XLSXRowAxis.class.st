"
I am the rows of a sheet, counted from the top.

	XLSXAxis rows lastOf: (XLSXArea from: 'B2:D9')	""9""
"
Class {
	#name : 'XLSXRowAxis',
	#superclass : 'XLSXAxis',
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'accessing' }
XLSXRowAxis >> across [

	^ self class columns
]

{ #category : 'areas' }
XLSXRowAxis >> area: anArea from: aNumber to: anotherNumber [

	^ anArea withRowsFrom: aNumber to: anotherNumber
]

{ #category : 'names of the format' }
XLSXRowAxis >> breaksName [

	^ #rowBreaks
]

{ #category : 'planning' }
XLSXRowAxis >> checkRoomFor: aShift in: aPlan [

	aPlan checkRoomForRows
]

{ #category : 'formulas' }
XLSXRowAxis >> copy: aToken by: aNumber [

	^ aToken movedByRows: aNumber columns: 0
]

{ #category : 'formulas' }
XLSXRowAxis >> corner: aCorner at: aNumber [

	^ aCorner withRow: aNumber
]

{ #category : 'names of the format' }
XLSXRowAxis >> drawingNumberName [

	^ #row
]

{ #category : 'names of the format' }
XLSXRowAxis >> drawingOffsetName [

	^ #rowOff
]

{ #category : 'areas' }
XLSXRowAxis >> firstOf: anArea [

	^ anArea firstRow
]

{ #category : 'formulas' }
XLSXRowAxis >> isFixedIn: aCorner [

	^ aCorner rowIsFixed
]

{ #category : 'areas' }
XLSXRowAxis >> lastOf: anArea [

	^ anArea lastRow
]

{ #category : 'planning' }
XLSXRowAxis >> loses: anElement in: aMarkupShift [

	^ false
]

{ #category : 'accessing' }
XLSXRowAxis >> maximum [

	^ XLSXReference maximumRow
]

{ #category : 'places' }
XLSXRowAxis >> move: aReference to: aNumber [

	^ XLSXReference row: aNumber column: aReference column
]

{ #category : 'moving' }
XLSXRowAxis >> moveCellsOf: aSheet by: aShift [

	aSheet shiftRows: aShift
]

{ #category : 'accessing' }
XLSXRowAxis >> nameOf: aNumber [

	^ aNumber printString
]

{ #category : 'accessing' }
XLSXRowAxis >> noun [

	^ 'row'
]

{ #category : 'places' }
XLSXRowAxis >> numberOf: aPlace [

	^ aPlace row
]

{ #category : 'names of the format' }
XLSXRowAxis >> oldAnchorIndexes [

	^ #( 3 7 )
]

{ #category : 'names of the format' }
XLSXRowAxis >> oldNumberName [

	^ #Row
]

{ #category : 'names of the format' }
XLSXRowAxis >> paneBefore: aString [

	^ aString copyReplaceAll: 'bottom' with: 'top'
]

{ #category : 'names of the format' }
XLSXRowAxis >> panesAfter [

	^ #( 'bottomLeft' 'bottomRight' )
]

{ #category : 'planning' }
XLSXRowAxis >> planFilter: anElement with: aMarkupShift [

	aMarkupShift checkHeadersOfFilter: anElement
]

{ #category : 'planning' }
XLSXRowAxis >> planTable: aTable in: aPlan [

	aPlan planRowsOfTable: aTable
]

{ #category : 'names of the format' }
XLSXRowAxis >> splitName [

	^ #ySplit
]

{ #category : 'planning' }
XLSXRowAxis >> wholeOfReport: aLocation area: anArea [

	| count |
	count := aLocation integerAt: #rowPageCount ifAbsent: [ 0 ].
	^ count = 0
		  ifTrue: [ anArea ]
		  ifFalse: [ anArea withRowsFrom: (anArea firstRow - count - 1 max: 1) to: anArea lastRow ]
]
