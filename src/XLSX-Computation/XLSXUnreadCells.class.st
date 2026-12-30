"
I stand for the cells of a sheet whose rows are made only when the workbook is written, with `XLSXSheet>>writeRowsWith:`. Whoever reads one of them is not computed.
"
Class {
	#name : 'XLSXUnreadCells',
	#superclass : 'SFCells',
	#category : 'XLSX-Computation-Engine',
	#package : 'XLSX-Computation',
	#tag : 'Engine'
}

{ #category : 'accessing' }
XLSXUnreadCells >> cellAtRow: row column: column [

	^ nil
]

{ #category : 'accessing' }
XLSXUnreadCells >> columnCount [

	^ XLSXReference maximumColumn
]

{ #category : 'accessing' }
XLSXUnreadCells >> contentAtRow: row column: column [

	^ XLSXNotComputed because: 'the rows of the sheet are made only when the workbook is written'
]

{ #category : 'enumerating' }
XLSXUnreadCells >> contentsDo: aBlock [
	"The engine asks for the formulas only, and nobody knows them yet."

	
]

{ #category : 'accessing' }
XLSXUnreadCells >> rowCount [
	"Any cell may be there, so nobody may leave out the last ones."

	^ XLSXReference maximumRow
]
