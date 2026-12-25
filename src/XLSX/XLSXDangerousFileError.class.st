"
I say that a file could harm the program that reads it: an archive that grows far beyond its size, a path that leaves the archive, or XML with entities. XLSXLimits holds the limits, and a program that trusts its files can raise them.

	[ XLSXWorkbook fromFile: 'bomb.xlsx' ]
		on: XLSXDangerousFileError
		do: [ :error | error messageText ]
"
Class {
	#name : 'XLSXDangerousFileError',
	#superclass : 'XLSXError',
	#category : 'XLSX-Errors',
	#package : 'XLSX',
	#tag : 'Errors'
}
