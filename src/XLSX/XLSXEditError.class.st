"
I refuse an edit that would break the workbook or change something without saying so. The workbook stays as it was before the edit.

	[ (workbook sheetNamed: 'Total') removeRow: 3 ]
		on: XLSXEditError
		do: [ :error | error messageText ]
"
Class {
	#name : 'XLSXEditError',
	#superclass : 'XLSXError',
	#category : 'XLSX-Errors',
	#package : 'XLSX',
	#tag : 'Errors'
}
