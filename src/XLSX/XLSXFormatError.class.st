"
I say that a file does not follow the format: an archive that is cut, XML that is not well formed, or a part that is missing.

	[ XLSXWorkbook fromBytes: #[ 1 2 3 ] ]
		on: XLSXFormatError
		do: [ :error | error messageText ]
"
Class {
	#name : 'XLSXFormatError',
	#superclass : 'XLSXError',
	#category : 'XLSX-Errors',
	#package : 'XLSX',
	#tag : 'Errors'
}
