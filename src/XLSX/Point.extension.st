Extension { #name : 'Point' }

{ #category : '*XLSX' }
Point >> asXLSXReference [
	"The column, then the row: 2@3 is B3."

	^ XLSXReference row: y column: x
]
