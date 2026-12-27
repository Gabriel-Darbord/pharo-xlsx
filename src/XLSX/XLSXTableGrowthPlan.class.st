"
I add records to a table. Each gets a new row with the styles of the last one, and the formulas of the calculated columns. A row of totals stays the last one.

	(table planToAddRows: { { 'Tea'. 3 }. { 'Milk'. 4 } }) run
"
Class {
	#name : 'XLSXTableGrowthPlan',
	#superclass : 'XLSXShiftPlan',
	#instVars : [
		'table',
		'records'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'instance creation' }
XLSXTableGrowthPlan class >> for: aTable rows: aCollection [
	"An error is signaled when a cell cannot hold one of the values."

	^ self new setTable: aTable rows: aCollection
]

{ #category : 'planning' }
XLSXTableGrowthPlan >> checkColumnFormulas [
	"The formula of a column is written for its first row of data."

	table columnElements do: [ :each |
			((each elementNamed: #calculatedColumnFormula) isNotNil and: [ (each elementNamed: #calculatedColumnFormula) booleanAt: #array ])
				ifTrue: [
						self refuse: ('the column {1} has an array formula, and only Excel can compute its cells' format:
								 { (each attributeAt: #name ifAbsent: [ '' ]) printString }) ] ]
]

{ #category : 'planning' }
XLSXTableGrowthPlan >> checkOtherTables [
	"The whole rows that come would also be in the table beside this one."

	table sheet tables do: [ :each |
			(each name ~= table name and: [ shift splits: each area ]) ifTrue: [
				self refuse: ('new rows would also cross the table {1}, which is beside it' format: { each name printString }) ] ]
]

{ #category : 'planning' }
XLSXTableGrowthPlan >> checkTable [

	table isFilledByExcel ifTrue: [ self refuse: 'Excel fills it from another source' ].
	table area isOneCell ifTrue: [ self refuse: 'it has only one cell' ].
	shift last > XLSXReference maximumRow ifTrue: [ self refuse: ('a sheet has only {1} rows' format: { XLSXReference maximumRow }) ].
	self checkColumnFormulas
]

{ #category : 'private' }
XLSXTableGrowthPlan >> contentOf: anObject [

	| content |
	content := anObject asXLSXContentIn: table sheet workbook calendar.
	^ content hasFormula
		  ifTrue: [ XLSXContent formula: (XLSXFormula checkedText: content formula) ]
		  ifFalse: [ content ]
]

{ #category : 'accessing' }
XLSXTableGrowthPlan >> formulas [
	"The words of the formula of each column, or nil. They are for the first row of data."

	^ table columnElements collect: [ :each |
			  (each elementNamed: #calculatedColumnFormula) ifNotNil: [ :element |
				  element text ifNotEmpty: [ :text | XLSXFormulaScanner tokensOf: text ] ] ]
]

{ #category : 'testing' }
XLSXTableGrowthPlan >> givesDataTo: aTable [

	^ aTable name = table name or: [ super givesDataTo: aTable ]
]

{ #category : 'testing' }
XLSXTableGrowthPlan >> isFree: anArea [
	"Whether the table can take these cells. An empty cell with a style is free."

	| sheet |
	sheet := table sheet.
	sheet cellsIn: anArea do: [ :each | each isEmpty ifFalse: [ ^ false ] ].
	^ (sheet mergedAreas , (sheet tables collect: [ :each | each area ]) , sheet arrayAreas anySatisfy: [ :each |
		   each intersects: anArea ]) not and: [ sheet filterArea isNil or: [ (sheet filterArea intersects: anArea) not ] ]
]

{ #category : 'planning' }
XLSXTableGrowthPlan >> plan [
	"The table may have other rows since the last time."

	self takeShift.
	self checkTable.
	self checkOtherTables.
	super plan.
	self planCells
]

{ #category : 'planning' }
XLSXTableGrowthPlan >> planCells [
	"The first record goes to the blank row of a table without data."

	| area start |
	area := table dataArea.
	start := area lastRow + shift count - records size.
	self performLast: [ self writeCellsFrom: start + 1 like: area ]
]

{ #category : 'initialization' }
XLSXTableGrowthPlan >> setTable: aTable rows: aCollection [

	| width |
	table := aTable.
	width := table area numberOfColumns.
	records := aCollection
		           collect: [ :each |
				           each size > width ifTrue: [
						           XLSXValueError signal: ('The table {1} has {2} columns, and a row has {3} values.' format: {
									            table name printString.
									            width.
									            each size }) ].
				           each collect: [ :value | self contentOf: value ] as: Array ]
		           as: Array.
	self takeShift
]

{ #category : 'private' }
XLSXTableGrowthPlan >> takeShift [
	"A row of totals always moves. Without one, the sheet needs new rows only when the cells below the table are not free."

	| area count needsRoom |
	area := table dataArea.
	count := table hasNoData
		         ifTrue: [ records size - 1 ]
		         ifFalse: [ records size ].
	needsRoom := count > 0 and: [
		             table hasTotals or: [ (self isFree: (area withRowsFrom: area lastRow + 1 to: area lastRow + count)) not ] ].
	self setShift: (XLSXTableGrowth table: table count: count needsRoom: needsRoom)
]

{ #category : 'private' }
XLSXTableGrowthPlan >> writeCellAt: aReference content: aContent formula: tokens style: aStyle [

	| cell |
	(aContent isEmpty and: [ tokens isNil and: [ aStyle isNil ] ]) ifTrue: [ ^ self ].
	cell := table sheet cellToEditAt: aReference.
	aStyle ifNotNil: [ cell style: aStyle ].
	aContent hasFormula ifTrue: [ ^ cell takeFormulaText: aContent formula ].
	aContent isEmpty ifFalse: [ ^ cell takeContent: aContent ].
	tokens ifNotNil: [ cell takeFormulaText: (XLSXFormulaScanner textOf: tokens) ]
]

{ #category : 'running' }
XLSXTableGrowthPlan >> writeCellsFrom: aRow like: anArea [
	"The area holds the rows that the table had. A value takes the place of the formula of its column."

	| formulas styles empty |
	formulas := self formulas.
	empty := XLSXContent empty.
	styles := (anArea firstColumn to: anArea lastColumn) collect: [ :column |
		          (table sheet cellAt: (XLSXReference row: anArea lastRow column: column)) ifNotNil: [ :cell | cell style ] ].
	records withIndexDo: [ :record :index |
			| row |
			row := aRow + index - 1.
			styles withIndexDo: [ :style :position |
					self
						writeCellAt: (XLSXReference row: row column: anArea firstColumn + position - 1)
						content: (record at: position ifAbsent: [ empty ])
						formula: ((formulas at: position ifAbsent: [ nil ]) ifNotNil: [ :tokens |
								 tokens collect: [ :each | each movedByRows: row - anArea firstRow columns: 0 ] ])
						style: style ] ]
]
