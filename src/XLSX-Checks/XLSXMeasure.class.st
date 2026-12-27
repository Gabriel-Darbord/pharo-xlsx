"
I measure how long a block takes, and how many bytes the memory of the image grows while it runs. I look at the memory often, so that I see its largest size and not the one at the end.

	(XLSXMeasure of: [ (1 to: 1000000) asArray ]) growth
"
Class {
	#name : 'XLSXMeasure',
	#superclass : 'Object',
	#instVars : [
		'duration',
		'growth',
		'startSize',
		'peakSize',
		'isDone'
	],
	#category : 'XLSX-Checks-Checks',
	#package : 'XLSX-Checks',
	#tag : 'Checks'
}

{ #category : 'instance creation' }
XLSXMeasure class >> of: aBlock [

	^ self new
		  measure: aBlock;
		  yourself
]

{ #category : 'measuring' }
XLSXMeasure class >> readRowsOf: aFileReference [
	"Walk over all the values of the first sheet."

	^ self of: [ (XLSXWorkbook fromFile: aFileReference) sheets first rowsDo: [ :row | row values ] ]
]

{ #category : 'measuring' }
XLSXMeasure class >> writeRows: aNumber to: aFileReference [
	"Write a sheet of ten columns row by row. The script checks/compare_large.py knows the values."

	^ self of: [
			  | book start |
			  book := XLSXWorkbook new.
			  start := Date year: 2000 month: 1 day: 1.
			  (book addSheetNamed: 'Large') writeRowsWith: [ :rows |
					  1 to: aNumber do: [ :row |
							  rows nextPut: {
									  row.
									  ('row {1}' format: { row }).
									  (row / 8.0).
									  (start addDays: row \\ 10000).
									  row even.
									  row negated.
									  'a & b'.
									  (row * 1000000).
									  nil.
									  'last' } ] ].
			  book writeTo: aFileReference ]
]

{ #category : 'accessing' }
XLSXMeasure >> duration [

	^ duration
]

{ #category : 'accessing' }
XLSXMeasure >> growth [
	"In bytes."

	^ growth
]

{ #category : 'private' }
XLSXMeasure >> look [

	peakSize := peakSize max: self memorySize
]

{ #category : 'measuring' }
XLSXMeasure >> measure: aBlock [

	Smalltalk garbageCollect.
	startSize := peakSize := self memorySize.
	isDone := false.
	[
		[ isDone ] whileFalse: [
				self look.
				20 milliSeconds wait ] ] forkAt: Processor userInterruptPriority.
	duration := [ aBlock ensure: [ isDone := true ] ] timeToRun.
	self look.
	growth := peakSize - startSize
]

{ #category : 'private' }
XLSXMeasure >> memorySize [
	"The bytes that the virtual machine took from the system."

	^ Smalltalk vm parameterAt: 3
]

{ #category : 'printing' }
XLSXMeasure >> printOn: aStream [

	aStream
		print: duration asMilliSeconds;
		nextPutAll: ' ms, the image grew by ';
		print: growth // 1000000;
		nextPutAll: ' MB, to at most ';
		print: peakSize // 1000000;
		nextPutAll: ' MB'
]
