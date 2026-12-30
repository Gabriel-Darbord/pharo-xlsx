"
I measure the computation of a large workbook: two formulas in each row, and two more that read all the rows. An edit must need much less time than the whole workbook, and the image may not grow too much.

	XLSXLargeComputationCheck rows: 100000 to: '/tmp/large-computed.xlsx' asFileReference

I print each time and size on the Transcript.
"
Class {
	#name : 'XLSXLargeComputationCheck',
	#superclass : 'Object',
	#instVars : [
		'file',
		'numberOfRows',
		'workbook',
		'edited'
	],
	#category : 'XLSX-Computation-Checks',
	#package : 'XLSX-Computation-Checks'
}

{ #category : 'checking' }
XLSXLargeComputationCheck class >> rows: anInteger to: aFileReference [

	^ self new
		  setRows: anInteger file: aFileReference;
		  run
]

{ #category : 'private' }
XLSXLargeComputationCheck >> addTotals [

	| sheet |
	workbook := XLSXWorkbook fromFile: file.
	sheet := workbook sheets first.
	sheet at: 'F1' putFormula: ('SUM(D1:D{1})' format: { numberOfRows }).
	sheet at: 'F2' putFormula: ('SUMIF(A1:A{1},5,D1:D{1})' format: { numberOfRows }).
	workbook writeTo: file
]

{ #category : 'private' }
XLSXLargeComputationCheck >> checkTotal [

	(workbook sheets first at: 'F1') = self total ifFalse: [ self error: 'The total is wrong' ]
]

{ #category : 'private' }
XLSXLargeComputationCheck >> edit: aNumber [

	edited add: aNumber.
	workbook sheets first at: 'A' , aNumber printString put: 1000
]

{ #category : 'private' }
XLSXLargeComputationCheck >> measure: aBlock named: aString [

	| measure |
	measure := XLSXMeasure of: aBlock.
	XLSXCheckRun log: aString , ': {1}' with: measure printString.
	measure growth > 500000000 ifTrue: [ self error: aString , ' needs too much memory' ].
	^ measure duration
]

{ #category : 'checking' }
XLSXLargeComputationCheck >> run [

	| all one |
	self writeWorkbook.
	self addTotals.
	XLSXCheckRun log: 'a workbook with {1} formulas' with: numberOfRows * 2 + 2.
	all := self
		       measure: [
				       workbook := XLSXWorkbook fromFile: file.
				       workbook compute ]
		       named: 'open and compute all'.
	self checkTotal.
	self
		measure: [
				self edit: 10.
				workbook compute ]
		named: 'compute after the first edit'.
	self checkTotal.
	one := self
		       measure: [
				       self edit: 11.
				       workbook compute ]
		       named: 'compute after another edit'.
	self checkTotal.
	one * 4 > all ifTrue: [ self error: 'An edit computes too much' ].
	self measure: [ workbook writeTo: file ] named: 'write'
]

{ #category : 'initialization' }
XLSXLargeComputationCheck >> setRows: anInteger file: aFileReference [

	numberOfRows := anInteger.
	file := aFileReference.
	edited := Set new
]

{ #category : 'private' }
XLSXLargeComputationCheck >> total [
	"What the first formula of the totals must give."

	^ (1 to: numberOfRows) inject: numberOfRows into: [ :sum :row | sum + ((self valueInRow: row) * (row \\ 13) * 2) ]
]

{ #category : 'private' }
XLSXLargeComputationCheck >> valueInRow: aNumber [

	^ (edited includes: aNumber)
		  ifTrue: [ 1000 ]
		  ifFalse: [ aNumber \\ 97 ]
]

{ #category : 'private' }
XLSXLargeComputationCheck >> writeWorkbook [
	"The last rows are not special, so the file says all that the computation has to read."

	| sheet |
	sheet := XLSXWorkbook new addSheetNamed: 'Orders'.
	sheet writeRowsWith: [ :rows |
			1 to: numberOfRows do: [ :row |
					rows nextPut: {
							(row \\ 97).
							(row \\ 13).
							(XLSXFormula text: ('A{1}*B{1}' format: { row })).
							(XLSXFormula text: ('C{1}*2+1' format: { row })) } ] ].
	sheet workbook writeTo: file
]
