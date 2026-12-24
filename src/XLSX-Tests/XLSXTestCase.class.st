"
I help the tests that read and edit small workbooks. `workbookWithRows:` gives a workbook of one sheet named `Sheet1`.
"
Class {
	#name : 'XLSXTestCase',
	#superclass : 'TestCase',
	#category : 'XLSX-Tests-Fixtures',
	#package : 'XLSX-Tests',
	#tag : 'Fixtures'
}

{ #category : 'testing' }
XLSXTestCase class >> isAbstract [

	^ self == XLSXTestCase
]

{ #category : 'private' }
XLSXTestCase >> reread: aWorkbook [

	^ XLSXWorkbook fromBytes: aWorkbook bytes
]

{ #category : 'private' }
XLSXTestCase >> workbookWithRows: aString [

	^ XLSXBookFixture new
		  rows: aString;
		  workbook
]
