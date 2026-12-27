"
I am the removal of a whole sheet, seen as the loss of all its rows. Every reference to the sheet, to its own names and to its tables is lost.
"
Class {
	#name : 'XLSXSheetRemoval',
	#superclass : 'XLSXShift',
	#instVars : [
		'tableNames'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'instance creation' }
XLSXSheetRemoval class >> of: aSheet [

	^ self
		  sheet: aSheet
		  axis: XLSXAxis rows
		  first: 1
		  count: XLSXReference maximumRow
]

{ #category : 'results' }
XLSXSheetRemoval >> applyAfter: aWorkbook [
	"All is done before."

	
]

{ #category : 'results' }
XLSXSheetRemoval >> applyBefore: aWorkbook [
	"No formula names the sheet, but some may find their cells in another way, or count the sheets."

	aWorkbook
		changed: self changedArea in: sheet;
		placesMoved;
		updateResults
]

{ #category : 'places' }
XLSXSheetRemoval >> placesFrom: aNumber to: anotherNumber [

	^ nil
]

{ #category : 'formulas' }
XLSXSheetRemoval >> reference: aReference in: aSheet [

	^ (self moves: aReference in: aSheet) ifFalse: [ aReference ]
]

{ #category : 'accessing' }
XLSXSheetRemoval >> refusal [

	^ 'The sheet {1} was not removed' format: { sheet name printString }
]

{ #category : 'formulas' }
XLSXSheetRemoval >> refuseFormula: aString of: aPlace in: aPlan [

	aPlan refuse: ('the formula {1} of {2} uses it' format: {
				 aString.
				 aPlace })
]

{ #category : 'testing' }
XLSXSheetRemoval >> splits: anArea [

	^ false
]

{ #category : 'accessing' }
XLSXSheetRemoval >> tableNames [

	^ tableNames ifNil: [ tableNames := sheet tables collect: [ :each | each name asLowercase ] ]
]

{ #category : 'formulas' }
XLSXSheetRemoval >> word: aToken in: aSheet [

	aToken isWord ifFalse: [ ^ aToken ].
	(self tableNames includes: (aToken text copyUpTo: $[) asLowercase) ifTrue: [ ^ nil ].
	^ (aToken isExternal not and: [ aToken sheetNames anySatisfy: [ :each | sheet isNamed: each ] ]) ifFalse: [ aToken ]
]
