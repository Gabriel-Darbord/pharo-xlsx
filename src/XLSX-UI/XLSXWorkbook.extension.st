Extension { #name : 'XLSXWorkbook' }

{ #category : '*XLSX-UI' }
XLSXWorkbook >> inspectionSheets: aBuilder [
	"A page for each sheet with cells. Its rows are read when the page is opened."

	<inspectorPresentationOrder: 0 title: 'Sheets'>
	| notebook |
	notebook := aBuilder newNotebook.
	self sheets do: [ :each |
			notebook addPage: (SpNotebookPage
					 title: (each isHidden
							  ifTrue: [ each name , ' (hidden)' ]
							  ifFalse: [ each name ])
					 provider: [ (XLSXSheetTable on: each) presentIn: aBuilder ]) ].
	^ notebook
]
