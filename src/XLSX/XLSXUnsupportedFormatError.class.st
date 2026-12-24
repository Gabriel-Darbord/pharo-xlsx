"
I say that a file is a spreadsheet in a format that this library does not read, such as .xls, .xlsb or .ods.

	[ XLSXWorkbook fromFile: 'old.xls' ]
		on: XLSXUnsupportedFormatError
		do: [ :error | error messageText ]
"
Class {
	#name : 'XLSXUnsupportedFormatError',
	#superclass : 'XLSXError',
	#category : 'XLSX-Errors',
	#package : 'XLSX',
	#tag : 'Errors'
}
