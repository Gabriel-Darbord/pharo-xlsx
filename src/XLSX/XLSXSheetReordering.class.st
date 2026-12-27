"
I give a sheet another place among the tabs. A formula such as SUM(May:July!A1) uses all the sheets between two others. I refuse to change which ones they are, because nobody can tell whether that is wanted.
	(XLSXSheetReordering of: sheet to: 1) newOrder
"
Class {
	#name : 'XLSXSheetReordering',
	#superclass : 'XLSXSheetChange',
	#instVars : [
		'position'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'instance creation' }
XLSXSheetReordering class >> of: aSheet to: aPosition [
	"The first sheet has the position 1."

	^ (self of: aSheet)
		  setPosition: aPosition;
		  yourself
]

{ #category : 'testing' }
XLSXSheetReordering >> changesNothing [

	^ (sheet workbook allSheets indexOf: sheet) = position
]

{ #category : 'accessing' }
XLSXSheetReordering >> newOrder [
	"The sheets as their tabs come afterwards."

	^ (sheet workbook allSheets copyWithout: sheet)
		  add: sheet beforeIndex: position;
		  yourself
]

{ #category : 'accessing' }
XLSXSheetReordering >> position [

	^ position
]

{ #category : 'accessing' }
XLSXSheetReordering >> refusal [

	^ 'The sheet {1} was not moved' format: { sheet name printString }
]

{ #category : 'formulas' }
XLSXSheetReordering >> refuseFormula: aString of: aPlace in: aPlan [

	aPlan refuse: ('the formula {1} of {2} uses all the sheets between two others, and they would not be the same ones' format: {
				 aString.
				 aPlace })
]

{ #category : 'initialization' }
XLSXSheetReordering >> setPosition: aNumber [

	position := aNumber
]

{ #category : 'private' }
XLSXSheetReordering >> sheets: aCollection between: ends [

	| places |
	places := ends collect: [ :each | aCollection indexOf: each ].
	^ aCollection copyFrom: places min to: places max
]

{ #category : 'formulas' }
XLSXSheetReordering >> word: aToken in: aSheet [
	"The first of the two ends is the one whose tab comes first."

	| workbook names ends old new |
	names := aToken sheetNames.
	(names size < 2 or: [ aToken isExternal ]) ifTrue: [ ^ aToken ].
	workbook := sheet workbook.
	ends := names collect: [ :each | workbook sheetNamed: each ifAbsent: [ ^ aToken ] ].
	old := self sheets: workbook allSheets between: ends.
	new := self sheets: self newOrder between: ends.
	old asIdentitySet = new asIdentitySet ifFalse: [ ^ nil ].
	^ (old indexOf: ends first) < (old indexOf: ends last) = ((new indexOf: ends first) < (new indexOf: ends last))
		  ifTrue: [ aToken ]
		  ifFalse: [ aToken withSheetNames: names reversed ]
]
