"
I remove a sheet with the parts that only it uses, such as its comments and its charts. I refuse when a formula, a name, a chart or a pivot table of another sheet needs it.

	(XLSXSheetRemovalPlan for: (XLSXSheetRemoval of: sheet)) run
"
Class {
	#name : 'XLSXSheetRemovalPlan',
	#superclass : 'XLSXShiftPlan',
	#instVars : [
		'removedParts'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'accessing' }
XLSXSheetRemovalPlan >> allSheets [

	^ super allSheets copyWithout: shift sheet
]

{ #category : 'planning' }
XLSXSheetRemovalPlan >> checkSheet [

	| sheet relations |
	sheet := shift sheet.
	sheet isHidden ifFalse: [
			(workbook allSheets count: [ :each | each isHidden not ]) = 1 ifTrue: [
				self refuse: 'a workbook needs one sheet that is not hidden' ] ].
	workbook hasMacros ifTrue: [
		self refuse: 'the macros of the workbook have a module for each sheet, and this library does not change macros' ].
	(workbook package partsWithType: 'revisionHeaders') ifNotEmpty: [
		self refuse: 'the workbook holds the history of its changes, which this library cannot change' ].
	relations := sheet part relationships.
	(#( 'slicer' 'timeline' ) anySatisfy: [ :each | (relations ofType: each) isNotEmpty ])
	| ((relations ofType: 'pivotTable') isNotEmpty and: [ (workbook package partsWithType: 'slicerCache') isNotEmpty ]) ifTrue: [
		self refuse: 'its slicers are tied to other parts of the workbook, which this library does not change' ]
]

{ #category : 'editing' }
XLSXSheetRemovalPlan >> chooseTabWithoutSheetAt: anIndex [
	"The view of the workbook says which tab is open and which one is the first on the screen."

	| document sheets |
	document := workbook document.
	sheets := workbook allSheets.
	document edit: [
			(document root elementsAt: #bookViews named: #workbookView) do: [ :view |
					#( activeTab firstSheet ) do: [ :each |
							| tab |
							tab := view integerAt: each ifAbsent: [ 0 ].
							tab = anIndex
								ifTrue: [
										tab := (sheets copyWithout: shift sheet) findFirst: [ :sheet | sheet isHidden not ].
										tab := tab - 1 max: 0 ]
								ifFalse: [ tab > anIndex ifTrue: [ tab := tab - 1 ] ].
							tab = (view integerAt: each ifAbsent: [ 0 ]) ifFalse: [ document setAttribute: each of: view to: tab ] ] ].
			(document root elementsAt: #customWorkbookViews named: #customWorkbookView)
				select: [ :each | (each integerAt: #activeSheetId) = shift sheet identifier ]
				thenDo: [ :each |
						document
							setAttribute: #activeSheetId
							of: each
							to: (sheets detect: [ :sheet | sheet isHidden not and: [ sheet ~~ shift sheet ] ]) identifier ] ]
]

{ #category : 'accessing' }
XLSXSheetRemovalPlan >> index [
	"The place of the sheet, from 0 as the names count it."

	^ (workbook allSheets indexOf: shift sheet) - 1
]

{ #category : 'planning' }
XLSXSheetRemovalPlan >> nameElements [

	^ super nameElements reject: [ :each | (each integerAt: #localSheetId) = self index ]
]

{ #category : 'private' }
XLSXSheetRemovalPlan >> namesOfPartsToChange [
	"The parts that go, and those that list them."

	^ (self removedParts collect: [ :each | each name ]) , {
		  workbook part name.
		  workbook part relationships part name }
]

{ #category : 'planning' }
XLSXSheetRemovalPlan >> partsWithType: aString do: aBlock [

	(workbook package partsWithType: aString) reject: [ :each | self removedParts includes: each ] thenDo: aBlock
]

{ #category : 'running' }
XLSXSheetRemovalPlan >> perform [

	| package index |
	workbook updateResults.
	shift applyBefore: workbook.
	package := workbook package.
	index := self index.
	self removedParts do: [ :each | package removePart: each ].
	self removeNamesOfSheetAt: index.
	self chooseTabWithoutSheetAt: index.
	workbook
		forgetSheet: shift sheet;
		forgetDependencies;
		removeCalculationChain
]

{ #category : 'accessing' }
XLSXSheetRemovalPlan >> placeOf: anObject [

	^ nil
]

{ #category : 'planning' }
XLSXSheetRemovalPlan >> plan [

	removedParts := nil.
	self
		forgetEdits;
		checkSheet;
		planSheets;
		planNames;
		planAllParts
]

{ #category : 'editing' }
XLSXSheetRemovalPlan >> removeNamesOfSheetAt: anIndex [
	"The names that only one sheet uses count the sheets."

	| document list gone |
	document := workbook document.
	list := document root elementNamed: #definedNames.
	list ifNil: [ ^ self ].
	gone := list elements select: [ :each | (each integerAt: #localSheetId) = anIndex ].
	(gone isNotEmpty and: [ gone size = list elements size ]) ifTrue: [ ^ document removeElement: list ].
	document edit: [
			gone do: [ :each | document removeElement: each ].
			list elements do: [ :each |
					| other |
					other := each integerAt: #localSheetId ifAbsent: [ 0 ].
					other > anIndex ifTrue: [ document setAttribute: #localSheetId of: each to: other - 1 ] ] ]
]

{ #category : 'accessing' }
XLSXSheetRemovalPlan >> removedParts [
	"The part of the sheet with those that nothing else leads to."

	| package kept |
	^ removedParts ifNil: [
			  package := workbook package.
			  kept := package partsReachableFrom: workbook part without: shift sheet part.
			  removedParts := (package partsReachableFrom: shift sheet part) reject: [ :each | kept includes: each ] ]
]

{ #category : 'accessing' }
XLSXSheetRemovalPlan >> sheets [

	^ super sheets copyWithout: shift sheet
]
