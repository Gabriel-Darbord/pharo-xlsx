"
I compute all the formulas of a workbook, and compare the results with those that the file has. The program that wrote the file, most often Excel, computed these.

	XLSXResultCheck on: 'originals' asFileReference to: 'results.tsv' asFileReference

Each difference gives a line: the file, the cell, `value` or `none`, the result in the file, the one that I computed or the reason why there is none, and the formula.
"
Class {
	#name : 'XLSXResultCheck',
	#superclass : 'Object',
	#instVars : [
		'file',
		'stored',
		'stream',
		'computed',
		'same'
	],
	#category : 'XLSX-Computation-Checks',
	#package : 'XLSX-Computation-Checks'
}

{ #category : 'running' }
XLSXResultCheck class >> on: aFolder to: aFile [
	"One line at the end counts the formulas and the results that are the same."

	^ self on: (aFolder files sorted: [ :a :b | a basename < b basename ]) writingTo: aFile
]

{ #category : 'running' }
XLSXResultCheck class >> on: files writingTo: aFile [

	aFile ensureDelete.
	aFile writeStreamDo: [ :stream |
			| check |
			check := self new setStream: stream.
			files do: [ :each | check checkFile: each ].
			check writeCounts ]
]

{ #category : 'private' }
XLSXResultCheck >> addressOf: aPlace [

	^ '{1}!{2}' format: {
			  aPlace first name.
			  aPlace last }
]

{ #category : 'running' }
XLSXResultCheck >> checkFile: aFileReference [
	"A file that the library refuses to read has other checks."

	| workbook |
	file := aFileReference basename.
	[
		workbook := XLSXWorkbook fromFile: aFileReference.
		stored := self resultsOf: workbook ]
		on: XLSXError
		do: [ ^ self ].
	stored ifEmpty: [ ^ self ].
	[ self compareWith: (XLSXComputationCheckRun computeAll: workbook) ]
		on: Error
		do: [ :error |
				self write: {
						'-'.
						'failed'.
						''.
						error description.
						'' } ]
]

{ #category : 'private' }
XLSXResultCheck >> compareWith: aComputation [

	| reasons |
	reasons := Dictionary new.
	aComputation notComputed do: [ :each |
			reasons
				at: {
						each cell sheet.
						each cell reference }
				put: each ].
	stored keysAndValuesDo: [ :place :old |
			| cell |
			cell := place first cellAt: place last.
			old third ifNotNil: [
					computed := computed + 1.
					cell text
						ifNil: [
								self write: {
										(self addressOf: place).
										'none'.
										(self textOf: old third).
										(reasons at: place ifPresent: [ :found | found reason ] ifAbsent: [ 'in an array' ]).
										old last } ]
						ifNotNil: [
								(self is: old third like: (self valueOf: cell))
									ifTrue: [ same := same + 1 ]
									ifFalse: [
											self write: {
													(self addressOf: place).
													'value'.
													(self textOf: old third).
													(self textOf: (self valueOf: cell)).
													old last } ] ] ] ]
]

{ #category : 'private' }
XLSXResultCheck >> is: anObject like: anotherObject [
	"The last digits of a number depend on the order of the additions."

	(anObject isNumber and: [ anotherObject isNumber ]) ifFalse: [ ^ anObject = anotherObject ].
	^ (anObject - anotherObject) abs <= (1.0e-12 * (anObject abs max: anotherObject abs))
]

{ #category : 'writing' }
XLSXResultCheck >> onOneLine: aString [

	^ String streamContents: [ :out |
			  aString do: [ :each |
					  each asInteger < 32
						  ifTrue: [ out << '\' << each asInteger asString ]
						  ifFalse: [ out nextPut: each ] ] ]
]

{ #category : 'private' }
XLSXResultCheck >> resultsOf: aWorkbook [
	"The type and the text of each cell that a formula fills, before the computation."

	| results |
	results := OrderedDictionary new.
	aWorkbook sheets do: [ :sheet |
			sheet formulaCellsDo: [ :cell |
					| area |
					area := cell resultArea.
					(sheet rowsIn: area) do: [ :row |
							row cellsToWrite select: [ :each | each column between: area firstColumn and: area lastColumn ] thenDo: [ :each |
									results
										at: {
												sheet.
												each reference }
										put: {
												each type.
												each text.
												(self valueOf: each).
												(cell formula ifNil: [ 'a data table' ]) } ] ] ] ].
	^ results
]

{ #category : 'initialization' }
XLSXResultCheck >> setStream: aStream [

	stream := aStream.
	computed := same := 0
]

{ #category : 'private' }
XLSXResultCheck >> textOf: anObject [

	^ anObject isString
		  ifTrue: [ anObject printString ]
		  ifFalse: [ anObject asString ]
]

{ #category : 'private' }
XLSXResultCheck >> valueOf: aCell [

	aCell type == #n ifTrue: [ ^ aCell number ].
	^ aCell text ifNotNil: [ aCell value ]
]

{ #category : 'writing' }
XLSXResultCheck >> write: strings [

	stream nextPutAll: file.
	strings do: [ :each |
			stream
				tab;
				nextPutAll: (self onOneLine: (each first: (each size min: 200))) ].
	stream lf
]

{ #category : 'writing' }
XLSXResultCheck >> writeCounts [

	stream
		<< '# ';
		print: same;
		<< ' of ';
		print: computed;
		<< ' results are the same';
		lf
]
