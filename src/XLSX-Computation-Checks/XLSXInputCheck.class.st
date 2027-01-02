"
I change inputs of workbooks at random, compute what the edits concern, and write the workbooks. Another program can then compute everything again and compare. So do I: a new computation of all the formulas of the written file must change no result.

	XLSXInputCheck on: 'originals' asFileReference to: 'inputs' asFileReference

The file `edits.tsv` of the folder says what I changed, and `problems.tsv` which results a new computation changed. The same workbook always gets the same edits.
"
Class {
	#name : 'XLSXInputCheck',
	#superclass : 'Object',
	#instVars : [
		'workbook',
		'file',
		'random',
		'edits',
		'problems',
		'texts'
	],
	#category : 'XLSX-Computation-Checks',
	#package : 'XLSX-Computation-Checks'
}

{ #category : 'running' }
XLSXInputCheck class >> on: originals to: aFolder [

	aFolder
		ensureDeleteAll;
		ensureCreateDirectory.
	aFolder / 'edits.tsv' writeStreamDo: [ :edits |
			aFolder / 'problems.tsv' writeStreamDo: [ :problems |
					| check |
					check := self new setEdits: edits problems: problems.
					check writeControlTo: aFolder / 'recalculated.xlsx'.
					(originals files sorted: [ :a :b | a basename < b basename ]) do: [ :each |
						check checkFile: each to: aFolder / each basename ] ] ]
]

{ #category : 'running' }
XLSXInputCheck >> checkFile: aFileReference to: aTarget [
	"A workbook without a formula, or one that the library refuses, is left out."

	file := aFileReference basename.
	random := XLSXCheckRandom new.
	[ self read: aFileReference ]
		on: XLSXError
		do: [ ^ self ].
	self hasFormula ifFalse: [ ^ self ].
	XLSXComputationCheckRun computeAll: workbook.
	3 timesRepeat: [
			self editInputs: 5.
			XLSXComputationCheckRun compute: workbook ].
	workbook writeTo: aTarget.
	self checkResultsOf: aTarget
]

{ #category : 'running' }
XLSXInputCheck >> checkResultsOf: aFileReference [
	"What an edit does not concern kept its result. When this is wrong for a cell, all the results change."

	| written computed |
	written := XLSXWorkbook fromFile: aFileReference.
	computed := XLSXWorkbook fromFile: aFileReference.
	XLSXComputationCheckRun computeAll: computed.
	written sheets with: computed sheets do: [ :old :new |
			old rows do: [ :row |
					row cells select: [ :each | each isResult ] thenDo: [ :each |
							| other |
							other := new cellAt: each reference.
							(each type == other type and: [ each text = other text ]) ifFalse: [
									self
										write: {
												file.
												old name.
												each reference asString.
												each text printString.
												other text printString.
												each formula printString }
										on: problems ] ] ] ]
]

{ #category : 'private' }
XLSXInputCheck >> edit: aCell [
	"The header of a table is a text that must stay unique, and the library refuses another one."

	| value |
	value := self valueAfter: aCell value.
	[ aCell value: value ]
		on: XLSXError
		do: [ ^ self ].
	self
		write: {
				file.
				aCell sheet name.
				aCell reference asString.
				value printString }
		on: edits
]

{ #category : 'running' }
XLSXInputCheck >> editInputs: anInteger [
	"Change so many inputs that a formula reads. I do not know which these are, so I change others too."

	| count tries |
	count := tries := 0.
	self inputs do: [ :cell |
			| before |
			(count = anInteger or: [ tries = 100 ]) ifTrue: [ ^ self ].
			tries := tries + 1.
			before := workbook cellsWithoutResult size.
			self edit: cell.
			workbook cellsWithoutResult size > before ifTrue: [ count := count + 1 ] ]
]

{ #category : 'testing' }
XLSXInputCheck >> hasFormula [

	workbook sheets do: [ :sheet | sheet formulaCellsDo: [ :cell | ^ true ] ].
	^ false
]

{ #category : 'private' }
XLSXInputCheck >> inputs [
	"The cells with a value that is not the one of a formula, in any order."

	| found |
	found := OrderedCollection new.
	workbook sheets do: [ :sheet |
		sheet rows do: [ :row | found addAll: (row cellsToWrite reject: [ :cell | cell isEmpty or: [ cell isResult ] ]) ] ].
	texts := (found collect: [ :each | each value ]) select: [ :each | each isString and: [ each isNotEmpty ] ].
	^ random shuffle: found asArray
]

{ #category : 'running' }
XLSXInputCheck >> read: aFileReference [
	"All of it, since a file may be damaged anywhere."

	workbook := XLSXWorkbook fromFile: aFileReference.
	workbook sheets do: [ :each | each rows ]
]

{ #category : 'initialization' }
XLSXInputCheck >> setEdits: aStream problems: anotherStream [

	edits := aStream.
	problems := anotherStream
]

{ #category : 'private' }
XLSXInputCheck >> valueAfter: aValue [
	"Most often a value of the same kind."

	(random nextInteger: 20) = 1 ifTrue: [ ^ nil ].
	(aValue isString and: [ texts isNotEmpty and: [ (random nextInteger: 10) > 2 ] ]) ifTrue: [ ^ random oneOf: texts ].
	({ true. false } includes: aValue) ifTrue: [ ^ aValue not ].
	(aValue isNumber and: [ (random nextInteger: 10) > 3 ]) ifTrue: [ ^ aValue + (random nextInteger: 9) ].
	^ random oneOf: {
			  0.
			  -3.
			  (random nextInteger: 1000).
			  ((random nextInteger: 100000) / 1000.0) }
]

{ #category : 'private' }
XLSXInputCheck >> write: strings on: aStream [

	strings do: [ :each | aStream nextPutAll: each withBlanksCondensed ] separatedBy: [ aStream tab ].
	aStream lf
]

{ #category : 'private' }
XLSXInputCheck >> writeControlTo: aFile [
	"A workbook with a wrong result. Another program that computes it again finds the right one."

	| sheet |
	sheet := XLSXWorkbook new addSheetNamed: 'Data'.
	sheet at: 'A1' putFormula: '1+1'.
	(sheet cellAt: 'A1') takeResult: (XLSXContent integer: 3).
	sheet workbook
		needsCalculation: false;
		writeTo: aFile
]
