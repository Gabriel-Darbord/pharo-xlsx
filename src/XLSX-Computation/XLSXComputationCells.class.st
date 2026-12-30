"
I give the engine the cells of a sheet of a file.

A formula that still has its result is a value like any other: only the formulas to compute are formulas for the engine. So an edit costs as much as what it changed, and not as much as the workbook. A row is read when a formula needs it.
"
Class {
	#name : 'XLSXComputationCells',
	#superclass : 'SFCells',
	#instVars : [
		'sheet',
		'wantedCells',
		'values',
		'sharedFormulas',
		'filteredAreas',
		'openRow',
		'openCells',
		'roundsAsShown',
		'largeAreas'
	],
	#category : 'XLSX-Computation-Engine',
	#package : 'XLSX-Computation',
	#tag : 'Engine'
}

{ #category : 'instance creation' }
XLSXComputationCells class >> sheet: aSheet [
	"For the computation of all its formulas."

	^ self sheet: aSheet wantedCells: nil
]

{ #category : 'instance creation' }
XLSXComputationCells class >> sheet: aSheet wantedCells: someCells [
	"Only these formulas are computed."

	^ self new setSheet: aSheet wantedCells: someCells
]

{ #category : 'accessing' }
XLSXComputationCells >> cellAtRow: row column: column [
	"The cell of the file, or nil. I keep the cells of the last row that somebody asked for, because the row may not."

	openRow = row ifFalse: [
			openRow := row.
			openCells := (sheet rowAt: row) ifNil: [ #(  ) ] ifNotNil: [ :found | found cellsToWrite ] ].
	^ openCells findBinary: [ :each | column - each column ] do: [ :found | found ] ifNone: [ nil ]
]

{ #category : 'accessing' }
XLSXComputationCells >> columnCount [

	^ largeAreas inject: sheet lastColumn into: [ :last :each | last max: each lastColumn ]
]

{ #category : 'accessing' }
XLSXComputationCells >> contentAtRow: row column: column [

	| rowValues |
	largeAreas ifNotEmpty: [
			(self largeAreaAtRow: row column: column) ifNotNil: [ :area |
				^ (XLSXNotComputed because: self reasonAgainstLargeArea) setRow: area firstRow column: area firstColumn ] ].
	row > values size ifTrue: [ ^ nil ].
	rowValues := (values at: row) ifNil: [ values at: row put: (self readValuesOfRow: row) ].
	^ column <= rowValues size ifTrue: [ rowValues at: column ]
]

{ #category : 'enumerating' }
XLSXComputationCells >> contentsDo: aBlock [
	"The engine asks for the formulas only."

	wantedCells ifNotNil: [ ^ wantedCells do: [ :each | self give: each to: aBlock ] ].
	sheet rows do: [ :row | row formulaCellsDo: [ :each | self give: each to: aBlock ] ]
]

{ #category : 'private' }
XLSXComputationCells >> dayOf: aDate [
	"A cell may hold a date in text, which counts as its number."

	aDate ifNil: [ ^ nil ].
	^ XLSXNumberParser numberFrom: (aDate asXLSXContentIn: sheet workbook calendar) text
]

{ #category : 'private' }
XLSXComputationCells >> errorOf: aCell [
	"Newer versions of Excel have errors that the engine does not know."

	^ SFError known at: aCell text ifAbsent: [ self unreadable: aCell text , ' is an error that the library does not know' ]
]

{ #category : 'private' }
XLSXComputationCells >> filteredAreas [
	"The areas of the filters that hide rows: that of the sheet, and those of its tables."

	^ filteredAreas ifNil: [
			  filteredAreas := ((sheet tables collect: [ :each | each root elementNamed: #autoFilter ]) copyWith:
				                    (XLSXFilter of: sheet) element)
				                   select: [ :each | each isNotNil and: [ (each elementNamed: #filterColumn) isNotNil ] ]
				                   thenCollect: [ :each | XLSXArea from: (each attributeAt: #ref ifAbsent: [ 'A1' ]) ] ]
]

{ #category : 'formulas' }
XLSXComputationCells >> formulaOf: aCell [
	"The formula for the engine. One that cannot be read is there too, and stops the computation of the cells that read it."

	| formula area |
	formula := [ self parsedFormulaOf: aCell ]
		           on: SFSyntaxError , XLSXFormatError
		           do: [ :error | self formulaOf: aCell because: 'the formula cannot be read: ' , error description ].
	(aCell formulaObject isArray or: [ aCell formulaObject isDataTable ]) ifFalse: [ ^ formula asSingle ].
	area := aCell resultArea.
	(area isOneCell and: [ aCell formulaObject coversOtherCells ]) ifTrue: [
		^ (self formulaOf: aCell because: 'the cells of the array do not begin at its formula') asSingle ].
	(self isTooLarge: area) ifTrue: [ ^ (self formulaOf: aCell because: self reasonAgainstLargeArea) asSingle ].
	^ formula asArrayOverRows: area numberOfRows columns: area numberOfColumns
]

{ #category : 'formulas' }
XLSXComputationCells >> formulaOf: aCell because: aReason [
	"One that cannot be computed."

	^ SFFormula
		  node: (XLSXStopNode text: aCell formulaObject text because: aReason)
		  syntax: XLSXComputationSyntax default
		  row: aCell row number
		  column: aCell column
]

{ #category : 'private' }
XLSXComputationCells >> give: aCell to: aBlock [
	"The engine does not know the other cells of a very large array, so I note that they have no value."

	(self isTooLarge: aCell resultArea) ifTrue: [ largeAreas add: aCell resultArea ].
	aBlock value: aCell row number value: aCell column value: (self formulaOf: aCell)
]

{ #category : 'testing' }
XLSXComputationCells >> hasDynamicArrayAtRow: row column: column [

	^ (self cellAtRow: row column: column) hasDynamicArray
]

{ #category : 'initialization' }
XLSXComputationCells >> initialize [

	super initialize.
	roundsAsShown := false.
	sharedFormulas := IdentityDictionary new.
	largeAreas := OrderedCollection new
]

{ #category : 'testing' }
XLSXComputationCells >> isRowFiltered: aNumber [
	"The file does not say who hid a row. Excel takes all the hidden rows of a filter that has a condition as rows that the filter hides."

	^ (self isRowHidden: aNumber) and: [ self filteredAreas anySatisfy: [ :area | aNumber between: area firstRow and: area lastRow ] ]
]

{ #category : 'testing' }
XLSXComputationCells >> isRowHidden: aNumber [

	^ (sheet rowAt: aNumber) ifNil: [ false ] ifNotNil: [ :row | row isHidden ]
]

{ #category : 'testing' }
XLSXComputationCells >> isTooLarge: anArea [

	^ anArea numberOfRows * anArea numberOfColumns > self maximumArraySize
]

{ #category : 'private' }
XLSXComputationCells >> largeAreaAtRow: row column: column [
	"The area of a very large array that has to be computed, or nil."

	^ largeAreas detect: [ :each | each includesRow: row column: column ] ifNone: [ nil ]
]

{ #category : 'private' }
XLSXComputationCells >> lastRow [
	"The last row of the file."

	^ sheet rows ifEmpty: [ 0 ] ifNotEmpty: [ :rows | rows last number ]
]

{ #category : 'formulas' }
XLSXComputationCells >> maximumArraySize [

	^ 1000000
]

{ #category : 'private' }
XLSXComputationCells >> numberOf: aCell [

	aCell text ifEmpty: [ ^ nil ].
	^ aCell number ifNil: [ self unreadable: aCell text printString , ' is not a number' ] ifNotNil: [ :number | number asFloat ]
]

{ #category : 'formulas' }
XLSXComputationCells >> parse: aString at: aReference [

	^ SFFormula
		  fromString: '=' , aString
		  syntax: XLSXComputationSyntax default
		  row: aReference row
		  column: aReference column
]

{ #category : 'formulas' }
XLSXComputationCells >> parsedFormulaOf: aCell [
	"Cells that share a formula share its tree too."

	| formula master |
	formula := aCell formulaObject.
	formula isDataTable ifTrue: [ ^ self formulaOf: aCell because: 'it is a data table' ].
	roundsAsShown ifTrue: [ ^ self formulaOf: aCell because: 'the workbook computes with the numbers as they are shown' ].
	(formula text isEmpty and: [ formula isShared ]) ifFalse: [ ^ self parse: formula text at: aCell reference ].
	formula checkMasterAt: aCell reference.
	master := formula master.
	^ (sharedFormulas at: master ifAbsentPut: [ self parse: master text at: master masterCell ])
		  copiedToRow: aCell row number
		  column: aCell column
]

{ #category : 'private' }
XLSXComputationCells >> readValuesOfRow: aNumber [

	| cells rowValues |
	cells := (sheet rowAt: aNumber) ifNil: [ ^ #(  ) ] ifNotNil: [ :row | row cellsToWrite ].
	cells ifEmpty: [ ^ #(  ) ].
	rowValues := Array new: cells last column.
	cells do: [ :each | rowValues at: each column put: (self valueOf: each) ].
	^ rowValues
]

{ #category : 'formulas' }
XLSXComputationCells >> reasonAgainstLargeArea [

	^ 'the array fills too many cells'
]

{ #category : 'initialization' }
XLSXComputationCells >> roundsAsShown: aBoolean [
	"Whether each result is rounded to the digits that its format shows, which the engine cannot do."

	roundsAsShown := aBoolean
]

{ #category : 'accessing' }
XLSXComputationCells >> rowCount [

	^ largeAreas inject: self lastRow into: [ :last :each | last max: each lastRow ]
]

{ #category : 'initialization' }
XLSXComputationCells >> setSheet: aSheet wantedCells: someCells [

	sheet := aSheet.
	wantedCells := someCells.
	values := Array new: self lastRow
]

{ #category : 'accessing' }
XLSXComputationCells >> sheet [
	"The sheet of the file."

	^ sheet
]

{ #category : 'private' }
XLSXComputationCells >> unreadable: aString [

	^ XLSXNotComputed because: 'a cell cannot be read: ' , aString
]

{ #category : 'private' }
XLSXComputationCells >> valueOf: aCell [
	"The value for the engine: a date is only a number with a format."

	| type |
	aCell text ifNil: [ ^ nil ].
	type := aCell type.
	type == #n ifTrue: [ ^ self numberOf: aCell ].
	type == #e ifTrue: [ ^ self errorOf: aCell ].
	^ [
		  type == #d
			  ifTrue: [ self dayOf: aCell value ]
			  ifFalse: [ aCell value ] ]
		  on: XLSXFormatError
		  do: [ :error | self unreadable: error messageText ]
]
