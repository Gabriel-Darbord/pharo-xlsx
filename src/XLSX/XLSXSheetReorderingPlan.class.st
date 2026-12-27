"
I give a sheet another place among the tabs. The workbook counts its sheets to say which one a name belongs to and which one is open, so I change these numbers too.
	(workbook planToMoveSheet: sheet to: 1) run
"
Class {
	#name : 'XLSXSheetReorderingPlan',
	#superclass : 'XLSXSheetChangePlan',
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'planning' }
XLSXSheetReorderingPlan >> checkUnknownParts [
	"The sheets keep their names."

	
]

{ #category : 'running' }
XLSXSheetReorderingPlan >> performShift [

	super performShift.
	workbook takeOrder: shift newOrder
]

{ #category : 'accessing' }
XLSXSheetReorderingPlan >> placeOfTab: aNumber [
	"Where the sheet that has this place goes. Both count from 0."

	^ (shift newOrder indexOf: (workbook allSheets at: aNumber + 1 ifAbsent: [ ^ aNumber ])) - 1
]

{ #category : 'planning' }
XLSXSheetReorderingPlan >> planLocalNames [
	"A name of one sheet says which one by its place, from 0."

	self nameElements do: [ :each |
			(each integerAt: #localSheetId) ifNotNil: [ :index |
					self
						set: #localSheetId
						of: each
						to: (self placeOfTab: index)
						in: workbook document ] ]
]

{ #category : 'planning' }
XLSXSheetReorderingPlan >> planSheetElement [
	"The element goes with all that it says, before or after the one whose place it takes."

	| document elements old neighbour source |
	document := workbook document.
	elements := document root elementsAt: #sheets named: #sheet.
	old := workbook allSheets indexOf: shift sheet.
	old = shift position ifTrue: [ ^ self ].
	neighbour := elements at: shift position.
	source := document sourceOf: (elements at: old).
	self edit: document with: [
			document
				insert: source at: (shift position < old
						 ifTrue: [ neighbour start ]
						 ifFalse: [ neighbour stop ]);
				removeElement: (elements at: old) ]
]

{ #category : 'planning' }
XLSXSheetReorderingPlan >> planTab: aSymbol of: aView [
	"The same sheet stays open. A tab counts as the first one when the view does not say it."

	| tab place |
	tab := aView integerAt: aSymbol ifAbsent: [ 0 ].
	place := self placeOfTab: tab.
	tab = place ifTrue: [ ^ self ].
	self
		set: aSymbol
		of: aView
		to: place
		in: workbook document
]

{ #category : 'planning' }
XLSXSheetReorderingPlan >> planViews [
	"When the first tab on the screen is the one that goes, the next one takes its place there. A workbook without a view opens its first sheet."

	| document views |
	document := workbook document.
	views := document root elementsAt: #bookViews named: #workbookView.
	(views isEmpty and: [ (self placeOfTab: 0) > 0 ]) ifTrue: [
			self edit: document with: [
					document
						add: ('<{1}><{2} activeTab="{3}"/></{1}>' format: {
									 (document prefixed: 'bookViews').
									 (document prefixed: 'workbookView').
									 (self placeOfTab: 0) })
						to: document root
						before: #( sheets ) ] ].
	views do: [ :view |
			self planTab: #activeTab of: view.
			(workbook allSheets at: (view integerAt: #firstSheet ifAbsent: [ 0 ]) + 1 ifAbsent: [ nil ]) == shift sheet ifFalse: [
				self planTab: #firstSheet of: view ] ]
]

{ #category : 'planning' }
XLSXSheetReorderingPlan >> planWorkbook [

	self
		planLocalNames;
		planViews;
		planSheetElement
]
