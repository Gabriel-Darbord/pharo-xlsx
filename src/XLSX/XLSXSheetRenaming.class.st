"
I give a sheet another name. A formula names a sheet before an exclamation mark, with quotes when the name needs them. The sheets of other workbooks and the strings of a formula are not mine.
	(XLSXSheetRenaming of: sheet to: 'Next month') formula: 'SUM(May!A1:A9)&""May!A1""' in: sheet	""'SUM(''Next month''!A1:A9)&""""May!A1""""'""

"
Class {
	#name : 'XLSXSheetRenaming',
	#superclass : 'XLSXSheetChange',
	#instVars : [
		'newName'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'instance creation' }
XLSXSheetRenaming class >> of: aSheet to: aString [

	^ (self of: aSheet)
		  setNewName: aString;
		  yourself
]

{ #category : 'results' }
XLSXSheetRenaming >> applyBefore: aWorkbook [
	"The sheets keep their order. Only the formulas that look for a name may have another result."

	self changesNothing ifFalse: [ aWorkbook placesMoved ]
]

{ #category : 'testing' }
XLSXSheetRenaming >> changesNothing [

	^ sheet name = newName
]

{ #category : 'testing' }
XLSXSheetRenaming >> isTaken: aString [
	"Whether a formula already uses the new name, for a sheet that the workbook does not have. It would find cells all at once."

	^ (newName isSameXLSXNameAs: aString) and: [ (sheet isNamed: aString) not ]
]

{ #category : 'places' }
XLSXSheetRenaming >> linkTo: aString [
	"A link may leave out the quotes that a formula needs."

	| prefix |
	prefix := aString first: (aString lastIndexOf: $!).
	prefix ifEmpty: [ ^ aString ].
	^ (sheet isNamed: (XLSXFormulaReference sheetNamesIn: prefix) first)
		  ifTrue: [ (XLSXFormulaReference prefixFor: { newName } like: prefix) , (aString allButFirst: prefix size) ]
		  ifFalse: [ aString ]
]

{ #category : 'accessing' }
XLSXSheetRenaming >> nameOfSheet: aString [

	^ (sheet isNamed: aString)
		  ifTrue: [ newName ]
		  ifFalse: [ aString ]
]

{ #category : 'accessing' }
XLSXSheetRenaming >> newName [

	^ newName
]

{ #category : 'places' }
XLSXSheetRenaming >> pivotTableNamed: aString [
	"The workbook, the sheet and the pivot table, as in [Book1.xlsx]May!PivotTable1."

	| start stop |
	start := aString lastIndexOf: $].
	stop := aString lastIndexOf: $!.
	^ (stop > start and: [ sheet isNamed: (aString copyFrom: start + 1 to: stop - 1) ])
		  ifTrue: [ (aString first: start) , newName , (aString allButFirst: stop - 1) ]
		  ifFalse: [ aString ]
]

{ #category : 'accessing' }
XLSXSheetRenaming >> refusal [

	^ 'The sheet {1} was not renamed' format: { sheet name printString }
]

{ #category : 'formulas' }
XLSXSheetRenaming >> refuseFormula: aString of: aPlace in: aPlan [

	aPlan refuse: ('the formula {1} of {2} already names a sheet {3}, which the workbook does not have' format: {
				 aString.
				 aPlace.
				 newName printString })
]

{ #category : 'initialization' }
XLSXSheetRenaming >> setNewName: aString [

	newName := aString
]

{ #category : 'formulas' }
XLSXSheetRenaming >> word: aToken in: aSheet [

	| names newNames |
	(aToken prefix isNil or: [ aToken isExternal ]) ifTrue: [ ^ aToken ].
	names := aToken sheetNames.
	(names anySatisfy: [ :each | self isTaken: each ]) ifTrue: [ ^ nil ].
	newNames := names collect: [ :each | self nameOfSheet: each ].
	^ newNames = names
		  ifTrue: [ aToken ]
		  ifFalse: [ aToken withSheetNames: newNames ]
]
