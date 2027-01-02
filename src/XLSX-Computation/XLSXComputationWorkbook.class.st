"
I am a workbook of a file for the engine, with its names, its tables, its calendar and its settings of the computation. I live for one computation only, so I never have to follow the edits.

	(XLSXComputationWorkbook on: workbook cells: workbook cellsWithoutResult) compute
"
Class {
	#name : 'XLSXComputationWorkbook',
	#superclass : 'SFWorkbook',
	#category : 'XLSX-Computation-Engine',
	#package : 'XLSX-Computation',
	#tag : 'Engine'
}

{ #category : 'instance creation' }
XLSXComputationWorkbook class >> on: aWorkbook [
	"For the computation of all formulas."

	^ self on: aWorkbook cells: nil
]

{ #category : 'instance creation' }
XLSXComputationWorkbook class >> on: aWorkbook cells: someCells [
	"Only these formulas are computed."

	^ self new setSource: aWorkbook cells: someCells
]

{ #category : 'initialization' }
XLSXComputationWorkbook >> addName: aName [
	"The relative references of a name are written for the cell A1."

	self
		define: aName name
		asFormula: (self formulaOfName: aName)
		onSheet: (aName sheet ifNotNil: [ :sheet | self sheetNamed: sheet name ])
]

{ #category : 'sheets' }
XLSXComputationWorkbook >> addSheet: aString cells: someCells [

	| sheet |
	sheet := XLSXComputationSheet
		         workbook: self
		         name: aString
		         position: sheets size + 1
		         cells: someCells.
	sheets add: sheet.
	sheetsByName at: aString asLowercase put: sheet.
	engine definitionsChanged.
	^ sheet
]

{ #category : 'initialization' }
XLSXComputationWorkbook >> addSheetsOf: aWorkbook cells: someCells rounded: aBoolean [
	"A sheet with a chart takes a place too, since `January:March!A1` counts the sheets."

	| wanted |
	wanted := someCells ifNotNil: [ someCells groupedBy: [ :each | each sheet ] ].
	aWorkbook allSheets do: [ :each |
			self
				addSheet: each name
				cells: (self cellsOf: each wantedCells: (wanted ifNotNil: [ wanted at: each ifAbsent: [ #(  ) ] ]) rounded: aBoolean) ]
]

{ #category : 'initialization' }
XLSXComputationWorkbook >> addTable: aTable [

	(self
		 defineTable: aTable name
		 area: ((self sheetNamed: aTable sheet name) areaFor: aTable area)
		 hasHeaders: aTable hasHeaders
		 hasTotals: aTable hasTotals) columnNames: aTable columnNames
]

{ #category : 'initialization' }
XLSXComputationWorkbook >> cellsOf: aSheet wantedCells: someCells rounded: aBoolean [

	aSheet isWorksheet ifFalse: [ ^ SFMemoryCells new ].
	aSheet rowSource ifNotNil: [ ^ XLSXUnreadCells new ].
	^ (XLSXComputationCells sheet: aSheet wantedCells: someCells)
		  roundsAsShown: aBoolean;
		  yourself
]

{ #category : 'private' }
XLSXComputationWorkbook >> formula: aString because: aReason [

	^ SFFormula
		  node: (XLSXStopNode text: aString because: aReason)
		  syntax: XLSXComputationSyntax default
		  row: 1
		  column: 1
]

{ #category : 'private' }
XLSXComputationWorkbook >> formulaOfName: aName [

	| syntax |
	syntax := XLSXComputationSyntax default.
	aName isMacro ifTrue: [ ^ self formula: aName formula because: aName name , ' is a macro' ].
	^ [ (SFFormula fromString: '=' , aName formula syntax: syntax) rewrittenBy: [ :node | node withWrappingAddresses ] ]
		  on: SFSyntaxError
		  do: [ :error |
				  self formula: aName formula because: ('the name {1} cannot be read: {2}' format: {
							   aName name.
							   error description }) ]
]

{ #category : 'initialization' }
XLSXComputationWorkbook >> initialize [

	super initialize.
	conventions := XLSXComputationConventions workbook: self.
	engine := XLSXComputationEngine on: self.
	library := XLSXComputationSyntax library
]

{ #category : 'definitions' }
XLSXComputationWorkbook >> linkedWorkbookNamed: aString [
	"A file gives other workbooks numbers. The number 0 is the workbook itself."

	aString = '0' ifTrue: [ ^ self ].
	engine isComputing ifTrue: [ XLSXComputationStop because: 'the formula reads another workbook' ].
	^ nil
]

{ #category : 'initialization' }
XLSXComputationWorkbook >> setSource: aWorkbook cells: someCells [

	| settings |
	aWorkbook calendar startsIn1904 ifTrue: [ conventions calendar: SFCalendar from1904 ].
	settings := aWorkbook document root elementNamed: #calcPr.
	settings ifNotNil: [ self takeSettings: settings ].
	self
		addSheetsOf: aWorkbook
		cells: someCells
		rounded: (settings isNotNil and: [ (settings booleanAt: #fullPrecision default: true) not ]).
	aWorkbook names do: [ :each | self addName: each ].
	aWorkbook allSheets do: [ :each | each tables do: [ :table | self addTable: table ] ]
]

{ #category : 'initialization' }
XLSXComputationWorkbook >> takeSettings: anElement [
	"How often a circle of formulas is computed, when the workbook allows circles."

	isIterative := anElement booleanAt: #iterate.
	(anElement integerAt: #iterateCount) ifNotNil: [ :count | maximumIterations := count ].
	(anElement attributeAt: #iterateDelta) ifNotNil: [ :text |
		(XLSXNumberParser numberFrom: text) ifNotNil: [ :number | maximumChange := number ] ]
]
