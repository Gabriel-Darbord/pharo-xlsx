Extension { #name : 'XLSXSheet' }

{ #category : '*XLSX-UI' }
XLSXSheet >> inspectionCells: aBuilder [

	<inspectorPresentationOrder: 0 title: 'Cells'>
	^ (XLSXSheetTable on: self) presentIn: aBuilder
]

{ #category : '*XLSX-UI' }
XLSXSheet >> inspectionCellsContext: aContext [
	"A sheet that holds a chart only has no cells."

	aContext active: self isWorksheet
]
