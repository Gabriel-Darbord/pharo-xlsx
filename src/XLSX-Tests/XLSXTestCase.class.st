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
XLSXTestCase >> newSheet [
	"The only sheet of a new workbook."

	^ XLSXWorkbook new addSheetNamed: 'Data'
]

{ #category : 'private' }
XLSXTestCase >> reread: aWorkbook [

	^ XLSXWorkbook fromBytes: aWorkbook bytes
]

{ #category : 'private' }
XLSXTestCase >> rereadSheet: aSheet [

	^ (self reread: aSheet workbook) sheetNamed: aSheet name
]

{ #category : 'private' }
XLSXTestCase >> rowsOf: aSheet [
	"The XML of the rows, as the workbook writes them."

	| source start |
	source := self sourceOf: aSheet.
	start := (source findString: '<sheetData>') + 11.
	^ source copyFrom: start to: (source findString: '</sheetData>') - 1
]

{ #category : 'private' }
XLSXTestCase >> sheetWithRows: aString [

	^ (self workbookWithRows: aString) sheets first
]

{ #category : 'private' }
XLSXTestCase >> sourceOf: aSheet [
	"The XML of the sheet as the workbook writes it."

	^ aSheet part contents utf8Decoded
]

{ #category : 'private' }
XLSXTestCase >> workbookWithRows: aString [

	^ XLSXBookFixture new
		  rows: aString;
		  workbook
]
