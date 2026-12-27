"
I make the edits that checks/random_edits.py wrote beside its workbooks, one after the other. The script checks/compare_sequences.py then compares what I write with its own model.

	XLSXSequenceCheck editFolder: '/tmp/sequences' asFileReference to: '/tmp/edited' asFileReference

For each workbook such as 1.xlsx I write the edited one, and a file 1.json with an answer for each edit: null, or why the library refused it. I ask each plan first, and what it says must be what then happens. A refused edit must leave nothing behind, so I also make the accepted edits alone on a second copy, and the two must be the same bytes.
"
Class {
	#name : 'XLSXSequenceCheck',
	#superclass : 'Object',
	#instVars : [
		'workbook',
		'answers'
	],
	#category : 'XLSX-Checks-Checks',
	#package : 'XLSX-Checks',
	#tag : 'Checks'
}

{ #category : 'running' }
XLSXSequenceCheck class >> editFile: aFile with: edits to: anotherFile [

	| check |
	check := self new.
	check edit: aFile with: edits.
	check workbook writeTo: anotherFile.
	(check answers anySatisfy: [ :each | each isNotNil ]) ifTrue: [
			| accepted control |
			accepted := OrderedCollection new.
			edits with: check answers do: [ :edit :answer | answer ifNil: [ accepted add: edit ] ].
			control := self new.
			control edit: aFile with: accepted.
			control workbook bytes = check workbook bytes ifFalse: [ self error: 'a refused edit left something behind' ] ].
	^ check answers
]

{ #category : 'running' }
XLSXSequenceCheck class >> editFolder: aFolder to: anotherFolder [
	"The answers of a workbook are an array, or a string when an error ended its edits."

	anotherFolder ensureCreateDirectory.
	(aFolder filesMatching: '*.json') do: [ :file |
			| edits workbook answers |
			edits := file readStreamDo: [ :stream | STONJSON fromStream: stream ].
			workbook := (#( 'xlsx' 'xlsm' ) collect: [ :each | file withExtension: each ]) detect: [ :each | each exists ].
			answers := [ self editFile: workbook with: edits to: anotherFolder / workbook basename ]
				           on: Error
				           do: [ :error |
						           '{1}: {2}' format: {
								           error class name.
								           error messageText } ].
			(anotherFolder / file basename)
				ensureDelete;
				writeStreamDo: [ :stream | STONJSON put: answers onStream: stream ] ]
]

{ #category : 'edits' }
XLSXSequenceCheck >> addRows: anEdit [

	| table |
	table := workbook sheets flatCollect: [ :each | each tables ] as: OrderedCollection.
	table := table detect: [ :each | each name = (anEdit at: #table) ].
	^ table planToAddRows: (anEdit at: #rows)
]

{ #category : 'edits' }
XLSXSequenceCheck >> addSheet: anEdit [

	workbook addSheetNamed: (anEdit at: #name).
	^ nil
]

{ #category : 'accessing' }
XLSXSequenceCheck >> answers [
	"One for each edit: nil, or why it is refused."

	^ answers
]

{ #category : 'edits' }
XLSXSequenceCheck >> clear: anEdit [

	(self sheetOf: anEdit) clearAt: (self placeOf: anEdit).
	^ nil
]

{ #category : 'running' }
XLSXSequenceCheck >> edit: aFileReference with: edits [

	workbook := XLSXWorkbook fromFile: aFileReference.
	answers := edits collect: [ :each | self make: each ]
]

{ #category : 'edits' }
XLSXSequenceCheck >> insertColumns: anEdit [

	^ (self sheetOf: anEdit) planToInsertColumns: (anEdit at: #count) before: (anEdit at: #place)
]

{ #category : 'edits' }
XLSXSequenceCheck >> insertRows: anEdit [

	^ (self sheetOf: anEdit) planToInsertRows: (anEdit at: #count) before: (anEdit at: #place)
]

{ #category : 'running' }
XLSXSequenceCheck >> make: anEdit [
	"Each kind of edit has its method, which answers a plan, or makes the edit and answers nil. Answer nil, or why the edit is refused."

	^ [ (self perform: ((anEdit at: #op) , ':') asSymbol with: anEdit) ifNotNil: [ :plan | self run: plan ] ]
		  on: XLSXError
		  do: [ :error | error messageText ]
]

{ #category : 'edits' }
XLSXSequenceCheck >> moveSheet: anEdit [

	^ workbook planToMoveSheet: (self sheetOf: anEdit) to: (anEdit at: #place)
]

{ #category : 'private' }
XLSXSequenceCheck >> placeOf: anEdit [

	^ XLSXReference row: (anEdit at: #row) column: (anEdit at: #column)
]

{ #category : 'edits' }
XLSXSequenceCheck >> putFormula: anEdit [

	(self sheetOf: anEdit) at: (self placeOf: anEdit) putFormula: (anEdit at: #text).
	^ nil
]

{ #category : 'edits' }
XLSXSequenceCheck >> putValue: anEdit [

	(self sheetOf: anEdit) at: (self placeOf: anEdit) put: (anEdit at: #value).
	^ nil
]

{ #category : 'edits' }
XLSXSequenceCheck >> removeColumns: anEdit [

	^ (self sheetOf: anEdit) planToRemoveColumnsFrom: (anEdit at: #place) to: (anEdit at: #place) + (anEdit at: #count) - 1
]

{ #category : 'edits' }
XLSXSequenceCheck >> removeRows: anEdit [

	^ (self sheetOf: anEdit) planToRemoveRowsFrom: (anEdit at: #place) to: (anEdit at: #place) + (anEdit at: #count) - 1
]

{ #category : 'edits' }
XLSXSequenceCheck >> removeSheet: anEdit [

	^ workbook planToRemoveSheet: (self sheetOf: anEdit)
]

{ #category : 'edits' }
XLSXSequenceCheck >> renameSheet: anEdit [

	^ workbook planToRenameSheet: (self sheetOf: anEdit) to: (anEdit at: #name)
]

{ #category : 'edits' }
XLSXSequenceCheck >> reopen: anEdit [
	"Go on with what would be in the file."

	workbook := XLSXWorkbook fromBytes: workbook bytes.
	^ nil
]

{ #category : 'running' }
XLSXSequenceCheck >> run: aPlan [
	"Answer nil, or why the plan is refused. The plan has to say it before."

	| said happened |
	said := aPlan refusal.
	aPlan isPossible = said isNil ifFalse: [ self error: 'the plan changes its mind' ].
	happened := [
		            aPlan run.
		            nil ]
		            on: XLSXError
		            do: [ :error | error messageText ].
	said = happened ifFalse: [
			self error: ('the plan says {1}, and {2} happens' format: {
						 said printString.
						 happened printString }) ].
	^ happened
]

{ #category : 'private' }
XLSXSequenceCheck >> sheetOf: anEdit [

	^ workbook sheetNamed: (anEdit at: #sheet)
]

{ #category : 'accessing' }
XLSXSequenceCheck >> workbook [

	^ workbook
]
