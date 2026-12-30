"
I compute the formulas of a workbook, put the results into its cells, and say which formulas have no result and why.

	workbook := XLSXWorkbook new.
	sheet := workbook addSheetNamed: 'Sales'.
	sheet at: 'A1' put: 12; at: 'A2' put: 30; at: 'A3' putFormula: 'SUM(A1:A2)'.
	computation := workbook compute.
	sheet at: 'A3'. """"42""""
	computation isComplete. """"true""""
	computation notComputed """"a collection of XLSXMissingResult""""

A formula that still has its result is not computed again. An edit takes away the results that it may change, so what I compute is what the edit concerns.
"
Class {
	#name : 'XLSXComputation',
	#superclass : 'Object',
	#instVars : [
		'workbook',
		'isWhole',
		'computedCount',
		'notComputed',
		'renewedCells'
	],
	#category : 'XLSX-Computation-Computing',
	#package : 'XLSX-Computation',
	#tag : 'Computing'
}

{ #category : 'instance creation' }
XLSXComputation class >> of: aWorkbook [
	"Compute what has no result, or all when the file says that its results are old."

	^ self new setWorkbook: aWorkbook isWhole: aWorkbook hasOldResults
]

{ #category : 'instance creation' }
XLSXComputation class >> ofAll: aWorkbook [

	^ self new setWorkbook: aWorkbook isWhole: true
]

{ #category : 'accessing' }
XLSXComputation >> computedCount [
	"How many formulas got a result."

	^ computedCount
]

{ #category : 'private' }
XLSXComputation >> contentFor: aValue [

	| type |
	type := aValue sfType.
	type == #number ifTrue: [ ^ self contentForNumber: aValue asFloat ].
	type == #text ifTrue: [ ^ self contentForText: aValue ].
	type == #logical ifTrue: [ ^ XLSXContent type: #b text: aValue asBit asString ].
	type == #empty ifTrue: [ ^ XLSXContent integer: 0 ].
	^ self contentForError: aValue
]

{ #category : 'private' }
XLSXComputation >> contentForError: anError [
	"The first versions of the format have eight errors. Excel writes #VALUE! for a later one."

	^ XLSXContent
		  type: #e
		  text: ((#( '#NULL!' '#DIV/0!' '#VALUE!' '#REF!' '#NAME?' '#NUM!' '#N/A' '#GETTING_DATA' ) includes: anError code)
				   ifTrue: [ anError code ]
				   ifFalse: [ '#VALUE!' ])
]

{ #category : 'private' }
XLSXComputation >> contentForNumber: aFloat [

	aFloat isFinite ifFalse: [ ^ XLSXContent type: #e text: '#NUM!' ].
	^ (aFloat isInteger or: [ aFloat fractionPart = 0.0 and: [ aFloat abs < 1.0e15 ] ])
		  ifTrue: [ XLSXContent integer: aFloat asInteger ]
		  ifFalse: [ XLSXContent float: aFloat ]
]

{ #category : 'private' }
XLSXComputation >> contentForText: aString [

	aString size > XLSXContent maximumStringSize ifTrue: [ ^ XLSXContent type: #e text: '#VALUE!' ].
	^ XLSXContent type: #str text: (XLSXEscapes encode: aString)
]

{ #category : 'computing' }
XLSXComputation >> finish [
	"When every formula has a result, Excel need not compute them again. It still does when the file asked for it before."

	isWhole ifTrue: [ workbook hasOldResults: false ].
	(self isComplete and: [ workbook sheets allSatisfy: [ :each | each rowSource isNil ] ]) ifTrue: [
		workbook needsCalculation: false ]
]

{ #category : 'private' }
XLSXComputation >> has: aCell content: aContent [

	aCell text ifNil: [ ^ false ].
	aCell type == aContent type ifFalse: [ ^ false ].
	^ aCell text = aContent text or: [ aCell type == #n and: [ aCell number = (XLSXNumberParser numberFrom: aContent text) ] ]
]

{ #category : 'initialization' }
XLSXComputation >> initialize [

	super initialize.
	computedCount := 0.
	notComputed := OrderedCollection new.
	renewedCells := OrderedCollection new
]

{ #category : 'testing' }
XLSXComputation >> isComplete [
	"Whether every formula that had to be computed has a result now."

	^ notComputed isEmpty
]

{ #category : 'testing' }
XLSXComputation >> isWhole [
	"Whether I compute all formulas, and not only those without a result."

	^ isWhole
]

{ #category : 'private' }
XLSXComputation >> leaveOut: aFormulaCell in: aSheet [
	"An old result may be wrong, so it does not stay."

	| cell |
	cell := aSheet cellAt: aFormulaCell column @ aFormulaCell row.
	cell isResult ifTrue: [ aSheet dropResultsIn: cell resultArea ].
	notComputed add: (XLSXMissingResult cell: cell value: (aFormulaCell resultAtRow: aFormulaCell row column: aFormulaCell column))
]

{ #category : 'accessing' }
XLSXComputation >> notComputed [
	"An XLSXMissingResult for each formula that has no result."

	^ notComputed asArray
]

{ #category : 'printing' }
XLSXComputation >> printOn: aStream [

	super printOn: aStream.
	aStream
		<< '(';
		print: computedCount;
		<< ' computed, ';
		print: notComputed size;
		<< ' not)'
]

{ #category : 'private' }
XLSXComputation >> put: aContent atRow: row column: column in: someCells [
	"A cell whose result stays the same is not touched."

	| cell |
	cell := someCells cellAtRow: row column: column.
	(cell isNotNil and: [ self has: cell content: aContent ]) ifTrue: [ ^ self ].
	cell := (someCells sheet rowToEditAt: row) cellToEditAt: column.
	cell takeResult: aContent.
	cell hasFormula ifTrue: [ renewedCells add: cell ]
]

{ #category : 'computing' }
XLSXComputation >> run [

	| cells |
	isWhole
		ifTrue: [ workbook updateResults ]
		ifFalse: [
				workbook dropVolatileResults.
				cells := workbook cellsWithoutResult.
				cells ifEmpty: [ ^ self ] ].
	self takeResultsFrom: ((XLSXComputationWorkbook on: workbook cells: cells)
			 compute;
			 yourself).
	workbook resultsAdded: renewedCells.
	self finish
]

{ #category : 'initialization' }
XLSXComputation >> setWorkbook: aWorkbook isWhole: aBoolean [

	workbook := aWorkbook.
	isWhole := aBoolean
]

{ #category : 'private' }
XLSXComputation >> take: aFormulaCell from: someCells [

	| result size |
	result := aFormulaCell result.
	size := aFormulaCell formula area ifNil: [ 1 @ 1 ].
	(aFormulaCell resultAtRow: aFormulaCell row column: aFormulaCell column) sfType == #notComputed ifTrue: [
		^ self leaveOut: aFormulaCell in: someCells sheet ].
	computedCount := computedCount + 1.
	aFormulaCell row to: aFormulaCell row + size y - 1 do: [ :row |
			aFormulaCell column to: aFormulaCell column + size x - 1 do: [ :column |
					self
						put: (self contentFor: (aFormulaCell resultAtRow: row column: column))
						atRow: row
						column: column
						in: someCells ] ]
]

{ #category : 'computing' }
XLSXComputation >> takeResultsFrom: aComputationWorkbook [

	aComputationWorkbook sheets do: [ :sheet | sheet formulaCellsDo: [ :each | self take: each from: sheet cells ] ]
]
