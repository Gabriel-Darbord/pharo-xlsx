Extension { #name : 'Object' }

{ #category : '*XLSX' }
Object >> asXLSXContentIn: aCalendar [
	"What a cell holds for me. Most objects have no place in a cell."

	XLSXValueError signal: ('A cell cannot hold {1}.' format: { (self printString truncateWithElipsisTo: 60) })
]

{ #category : '*XLSX' }
Object >> isXLSXErrorValue [
	"Whether the receiver is an error that a cell of a workbook shows, such as #N/A."

	^ false
]
