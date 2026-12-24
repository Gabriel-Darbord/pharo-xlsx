"
I am the error of this library: a file that cannot be read, a value that cannot be written, or an edit that would break a workbook. My subclasses say which.

	[ XLSXWorkbook fromFile: 'letter.docx' ]
		on: XLSXError
		do: [ :error | error messageText ]
"
Class {
	#name : 'XLSXError',
	#superclass : 'Error',
	#category : 'XLSX-Errors',
	#package : 'XLSX',
	#tag : 'Errors'
}
