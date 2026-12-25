"
I put empty rows before a row. The rows from there go down. An area that begins above and ends below grows.
"
Class {
	#name : 'XLSXRowInsertion',
	#superclass : 'XLSXShift',
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'editing' }
XLSXRowInsertion >> applyAfter: aWorkbook [
	"A formula that covers the new rows, such as one that counts rows, may have another result."

	aWorkbook
		placesMoved;
		changed: self rows in: sheet
]

{ #category : 'editing' }
XLSXRowInsertion >> applyBefore: aWorkbook [
	"No cell is lost, so all formulas keep their cells."

	
]

{ #category : 'errors' }
XLSXRowInsertion >> refusal [

	^ 'No row was added before the row {1} of the sheet {2}' format: {
			  first.
			  sheet name printString }
]

{ #category : 'moving' }
XLSXRowInsertion >> rowsFrom: top to: bottom [

	| start stop maximum |
	maximum := XLSXReference maximumRow.
	start := top.
	stop := bottom.
	(stop >= first and: [ stop < maximum ]) ifTrue: [ stop := stop + count min: maximum ].
	(start >= first and: [ start > 1 or: [ bottom < maximum ] ]) ifTrue: [ start := start + count ].
	^ start <= maximum ifTrue: [
			  {
				  start.
				  stop } ]
]

{ #category : 'testing' }
XLSXRowInsertion >> splits: anArea [

	^ first > anArea firstRow and: [ first <= anArea lastRow ]
]
