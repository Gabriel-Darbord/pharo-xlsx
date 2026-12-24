"
I say that a workbook is protected by a password. The library does not decrypt it.

	[ XLSXWorkbook fromFile: 'secret.xlsx' ]
		on: XLSXEncryptedFileError
		do: [ :error | error messageText ]
"
Class {
	#name : 'XLSXEncryptedFileError',
	#superclass : 'XLSXError',
	#category : 'XLSX-Errors',
	#package : 'XLSX',
	#tag : 'Errors'
}
