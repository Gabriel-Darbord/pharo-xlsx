"
I am the columns of a sheet, counted from the left. For a reader I give a column its letters.

	XLSXAxis columns lastOf: (XLSXArea from: 'B2:D9').	""4""
	XLSXAxis columns nameOf: 4	""'D'""
"
Class {
	#name : 'XLSXColumnAxis',
	#superclass : 'XLSXAxis',
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'accessing' }
XLSXColumnAxis >> across [

	^ self class rows
]

{ #category : 'areas' }
XLSXColumnAxis >> area: anArea from: aNumber to: anotherNumber [

	^ anArea withColumnsFrom: aNumber to: anotherNumber
]

{ #category : 'names of the format' }
XLSXColumnAxis >> breaksName [

	^ #colBreaks
]

{ #category : 'planning' }
XLSXColumnAxis >> checkRoomFor: aShift in: aPlan [

	aPlan checkRoomForColumns
]

{ #category : 'formulas' }
XLSXColumnAxis >> copy: aToken by: aNumber [

	^ aToken movedByRows: 0 columns: aNumber
]

{ #category : 'formulas' }
XLSXColumnAxis >> corner: aCorner at: aNumber [

	^ aCorner withColumn: aNumber
]

{ #category : 'names of the format' }
XLSXColumnAxis >> drawingNumberName [

	^ #col
]

{ #category : 'names of the format' }
XLSXColumnAxis >> drawingOffsetName [

	^ #colOff
]

{ #category : 'areas' }
XLSXColumnAxis >> firstOf: anArea [

	^ anArea firstColumn
]

{ #category : 'formulas' }
XLSXColumnAxis >> isFixedIn: aCorner [

	^ aCorner columnIsFixed
]

{ #category : 'areas' }
XLSXColumnAxis >> lastOf: anArea [

	^ anArea lastColumn
]

{ #category : 'planning' }
XLSXColumnAxis >> loses: anElement in: aMarkupShift [

	^ aMarkupShift visitWidths: anElement
]

{ #category : 'accessing' }
XLSXColumnAxis >> maximum [

	^ XLSXReference maximumColumn
]

{ #category : 'places' }
XLSXColumnAxis >> move: aReference to: aNumber [

	^ XLSXReference row: aReference row column: aNumber
]

{ #category : 'moving' }
XLSXColumnAxis >> moveCellsOf: aSheet by: aShift [

	aSheet shiftColumns: aShift
]

{ #category : 'accessing' }
XLSXColumnAxis >> nameOf: aNumber [

	^ XLSXReference nameOfColumn: aNumber
]

{ #category : 'accessing' }
XLSXColumnAxis >> noun [

	^ 'column'
]

{ #category : 'places' }
XLSXColumnAxis >> numberOf: aPlace [

	^ aPlace column
]

{ #category : 'names of the format' }
XLSXColumnAxis >> oldAnchorIndexes [

	^ #( 1 5 )
]

{ #category : 'names of the format' }
XLSXColumnAxis >> oldNumberName [

	^ #Column
]

{ #category : 'names of the format' }
XLSXColumnAxis >> paneBefore: aString [

	^ aString copyReplaceAll: 'Right' with: 'Left'
]

{ #category : 'names of the format' }
XLSXColumnAxis >> panesAfter [

	^ #( 'topRight' 'bottomRight' )
]

{ #category : 'planning' }
XLSXColumnAxis >> planFilter: anElement with: aMarkupShift [

	aMarkupShift planColumnsOfFilter: anElement
]

{ #category : 'planning' }
XLSXColumnAxis >> planTable: aTable in: aPlan [

	aPlan planColumnsOfTable: aTable
]

{ #category : 'names of the format' }
XLSXColumnAxis >> splitName [

	^ #xSplit
]

{ #category : 'planning' }
XLSXColumnAxis >> wholeOfReport: aLocation area: anArea [
	"A filter has its name, its value and an empty column."

	| count |
	count := aLocation integerAt: #colPageCount ifAbsent: [ 0 ].
	^ count = 0
		  ifTrue: [ anArea ]
		  ifFalse: [
				  anArea
					  withColumnsFrom: anArea firstColumn
					  to: (anArea lastColumn max: (anArea firstColumn + (count * 3) - 2 min: XLSXReference maximumColumn)) ]
]
