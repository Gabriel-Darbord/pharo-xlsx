"
I am the formula of a cell. Several cells may share one formula: then I translate the text of the first cell to the place of mine, as copying the cell would.

	(sheet cellAt: 'B3') formula.	""'B1+B2'""
	(sheet cellAt: 'B3') formulaObject isShared
"
Class {
	#name : 'XLSXFormula',
	#superclass : 'Object',
	#instVars : [
		'text',
		'kind',
		'area',
		'sharedIndex',
		'master',
		'masterCell'
	],
	#category : 'XLSX-Formulas',
	#package : 'XLSX',
	#tag : 'Formulas'
}

{ #category : 'accessing' }
XLSXFormula >> area [
	^ area
]

{ #category : 'testing' }
XLSXFormula >> isArray [

	^ kind == #array
]

{ #category : 'testing' }
XLSXFormula >> isDataTable [

	^ kind == #dataTable
]

{ #category : 'testing' }
XLSXFormula >> isMaster [
	"Whether other cells may share my text."

	^ self isShared and: [ text isNotEmpty ]
]

{ #category : 'testing' }
XLSXFormula >> isShared [

	^ kind == #shared
]

{ #category : 'accessing' }
XLSXFormula >> kind [
	^ kind
]

{ #category : 'accessing' }
XLSXFormula >> masterCell [

	^ masterCell
]

{ #category : 'initialization' }
XLSXFormula >> setCell: aReference [
	"The place that my text is written for."

	masterCell := aReference
]

{ #category : 'initialization' }
XLSXFormula >> setKind: aSymbol text: aString area: anArea sharedIndex: anInteger [

	kind := aSymbol.
	text := aString.
	area := anArea.
	sharedIndex := anInteger
]

{ #category : 'initialization' }
XLSXFormula >> setMaster: aFormula [

	master := aFormula
]

{ #category : 'accessing' }
XLSXFormula >> sharedIndex [
	^ sharedIndex
]

{ #category : 'accessing' }
XLSXFormula >> text [
	"The text in the file, which is empty when I share the formula of another cell."

	^ text
]

{ #category : 'accessing' }
XLSXFormula >> textAt: aReference [
	"The text for the cell at this place, without the equals sign. A data table has none."

	text isNotEmpty ifTrue: [ ^ text ].
	kind == #dataTable ifTrue: [ ^ nil ].
	self isShared ifFalse: [ ^ '' ].
	master ifNil: [
			XLSXFormatError signal: ('The cell {1} shares the formula {2}, which no cell gives.' format: {
						 aReference.
						 sharedIndex }) ].
	^ XLSXFormulaScanner
		  translate: master text
		  byRows: aReference row - master masterCell row
		  columns: aReference column - master masterCell column
]
