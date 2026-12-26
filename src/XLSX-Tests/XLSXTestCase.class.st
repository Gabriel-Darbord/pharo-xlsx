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

{ #category : 'support' }
XLSXTestCase >> anchor: attributes from: aRow offset: anOffset to: anotherRow offset: anotherOffset [
	"The rows of an anchor count from 0."

	^ '<d:twoCellAnchor{1}><d:from><d:col>1</d:col><d:colOff>0</d:colOff><d:row>{2}</d:row><d:rowOff>{3}</d:rowOff></d:from><d:to><d:col>4</d:col><d:colOff>0</d:colOff><d:row>{4}</d:row><d:rowOff>{5}</d:rowOff></d:to></d:twoCellAnchor>'
		  format: {
				  attributes.
				  aRow.
				  anOffset.
				  anotherRow.
				  anotherOffset }
]

{ #category : 'support' }
XLSXTestCase >> assertRefused: aBlock in: aWorkbook because: aString [
	"A refused change changes nothing."

	| before |
	before := aWorkbook bytes.
	self
		should: aBlock
		raise: XLSXEditError
		whoseDescriptionIncludes: aString
		description: 'The reason of the refusal'.
	self assert: aWorkbook bytes equals: before
]

{ #category : 'support' }
XLSXTestCase >> formulasOf: aSheet [
	"The addresses of the cells with their formulas, in a string."

	^ ' ' join: (Array streamContents: [ :stream |
				   aSheet formulaCellsDo: [ :each |
						   stream nextPut: ('{1}={2}' format: {
									    each reference.
									    each formula }) ] ])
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

{ #category : 'support' }
XLSXTestCase >> textOf: aName in: aWorkbook [
	"What the part holds after the workbook was written."

	^ (((self reread: aWorkbook) package partNamed: aName) ifNil: [ ^ nil ]) contents utf8Decoded
]

{ #category : 'support' }
XLSXTestCase >> workbookWith: aString [
	"A workbook with one sheet that holds this."

	^ XLSXBookFixture new
		  sheet: 'Data' with: aString;
		  workbook
]

{ #category : 'support' }
XLSXTestCase >> workbookWithDrawing: anAnchor chart: aFormula [

	^ XLSXBookFixture new
		  sheet: 'Data' with: '<sheetData/><drawing r:id="rId1"/>';
		  relationshipsOfSheet: 1 are: { ('drawing' -> '../drawings/drawing1.xml') };
		  part: 'xl/drawings/drawing1.xml'
		  type: 'openxmlformats-officedocument.drawing+xml'
		  contents:
			  ('<d:wsDr xmlns:d="http://schemas.openxmlformats.org/drawingml/2006/spreadsheetDrawing">{1}</d:wsDr>' format: { anAnchor });
		  part: 'xl/drawings/_rels/drawing1.xml.rels'
		  contents: (XLSXBookFixture new relationships: { ('chart' -> '../charts/chart1.xml') });
		  part: 'xl/charts/chart1.xml'
		  type: 'openxmlformats-officedocument.drawingml.chart+xml'
		  contents:
			  ('<c:chartSpace xmlns:c="http://schemas.openxmlformats.org/drawingml/2006/chart"><c:f>{1}</c:f></c:chartSpace>' format:
					   { aFormula });
		  workbook
]

{ #category : 'private' }
XLSXTestCase >> workbookWithRows: aString [

	^ XLSXBookFixture new
		  rows: aString;
		  workbook
]
