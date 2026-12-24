"
I say that a value has no place in a cell, or that the content of a cell is not what its type says.

	[ (workbook sheetNamed: 'Total') at: 'A1' put: Object new ]
		on: XLSXValueError
		do: [ :error | error messageText ]
"
Class {
	#name : 'XLSXValueError',
	#superclass : 'XLSXError',
	#category : 'XLSX-Errors',
	#package : 'XLSX',
	#tag : 'Errors'
}
