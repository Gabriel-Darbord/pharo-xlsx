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

	^ self sheet: aSheet first: 1 count: XLSXReference maximumRow
]

{ #category : 'editing' }
XLSXSheetRemoval >> applyAfter: aWorkbook [
	"All is done before."

	
]

{ #category : 'editing' }
XLSXSheetRemoval >> applyBefore: aWorkbook [
	"No formula names the sheet, but some may find their cells in another way, or count the sheets."

	aWorkbook
		changed: self rows in: sheet;
		placesMoved;
		updateResults
]

{ #category : 'moving' }
XLSXSheetRemoval >> reference: aReference in: aSheet [

	^ (self moves: aReference in: aSheet) ifFalse: [ aReference ]
]

{ #category : 'errors' }
XLSXSheetRemoval >> refusal [

	^ 'The sheet {1} was not removed' format: { sheet name printString }
]

{ #category : 'moving' }
XLSXSheetRemoval >> rowsFrom: top to: bottom [

	^ nil
]

{ #category : 'testing' }
XLSXSheetRemoval >> splits: anArea [

	^ false
]

{ #category : 'accessing' }
XLSXSheetRemoval >> tableNames [

	^ tableNames ifNil: [ tableNames := sheet tables collect: [ :each | each name asLowercase ] ]
]

{ #category : 'moving' }
XLSXSheetRemoval >> word: aToken in: aSheet [

	| mark |
	aToken isWord ifFalse: [ ^ aToken ].
	(self tableNames includes: (aToken text copyUpTo: $[) asLowercase) ifTrue: [ ^ nil ].
	mark := aToken text indexOf: $!.
	(mark > 0 and: [ (XLSXFormulaReference sheetNamesIn: (aToken text first: mark)) anySatisfy: [ :each | each sameAs: sheet name ] ])
		ifTrue: [ ^ nil ].
	^ aToken
]
