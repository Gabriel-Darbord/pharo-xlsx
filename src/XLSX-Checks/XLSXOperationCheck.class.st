"
I try each operation that changes the rows, the columns, the sheets or a table on each workbook of a folder. I write a copy for each one that works, so that a script can compare it with the original.

	XLSXOperationCheck on: '/tmp/workbooks' asFileReference to: '/tmp/edited' asFileReference

The file operations.tsv says what happened. A line has the workbook, the operation, one word, the sheet, and the place or the reason:

- OK: the copy is written.
- REFUSED: the library refused it with this reason. I see that the workbook is then the same as one that nobody touched: what it holds, what it writes, and what it writes after another edit. Then I try the next place in the same workbook.
- NOTHING: the workbook has nothing for the operation, such as no table.
- UNREADABLE: the library cannot open the workbook.
- ERROR: a fault of the library.
"
Class {
	#name : 'XLSXOperationCheck',
	#superclass : 'Object',
	#instVars : [
		'folder',
		'log',
		'file',
		'kind'
	],
	#category : 'XLSX-Checks-Checks',
	#package : 'XLSX-Checks',
	#tag : 'Checks'
}

{ #category : 'accessing' }
XLSXOperationCheck class >> kinds [
	"Each one has a method that answers what to try."

	^ #( rowsAdded rowsRemoved columnsAdded columnsRemoved sheetAdded sheetRemoved sheetRenamed sheetMoved tableGrown )
]

{ #category : 'running' }
XLSXOperationCheck class >> on: aFolder to: anotherFolder [

	self kinds do: [ :each | (anotherFolder / each asString) ensureCreateDirectory ].
	(anotherFolder / 'operations.tsv')
		ensureDelete;
		writeStreamDo: [ :stream |
				aFolder files
					select: [ :each | #( 'xlsx' 'xlsm' ) includes: each extension ]
					thenDo: [ :each | (self new setFolder: anotherFolder log: stream file: each) run ] ]
]

{ #category : 'running' }
XLSXOperationCheck >> attemptsIn: aWorkbook [
	"Each one has a sheet, a place and a block that makes the edit."

	^ self perform: (kind , 'In:') asSymbol with: aWorkbook
]

{ #category : 'refusals' }
XLSXOperationCheck >> checkNothingChangedIn: aWorkbook [
	"A workbook that nobody touched must hold the same and write the same bytes."

	| control |
	control := XLSXWorkbook fromFile: file.
	(self dumpOf: aWorkbook) = (self dumpOf: control) ifFalse: [ self error: 'the refused edit changed the workbook' ].
	aWorkbook bytes = control bytes ifFalse: [ self error: 'the refused edit changed the file' ]
]

{ #category : 'operations' }
XLSXOperationCheck >> columnsAddedIn: aWorkbook [

	^ self columnsIn: aWorkbook do: [ :sheet :column | sheet insertColumns: 2 before: column ]
]

{ #category : 'private' }
XLSXOperationCheck >> columnsIn: aWorkbook do: aBlock [

	| columns |
	aWorkbook sheets do: [ :sheet |
			columns := Set new.
			sheet cellsDo: [ :each | columns add: each reference column ].
			columns ifNotEmpty: [ ^ self places: columns asArray sort in: sheet do: aBlock ] ].
	^ #(  )
]

{ #category : 'operations' }
XLSXOperationCheck >> columnsRemovedIn: aWorkbook [

	^ self columnsIn: aWorkbook do: [ :sheet :column | sheet removeColumnsFrom: column to: column + 1 ]
]

{ #category : 'refusals' }
XLSXOperationCheck >> dumpOf: aWorkbook [

	^ String streamContents: [ :stream | (XLSXDump on: stream) dump: aWorkbook ]
]

{ #category : 'private' }
XLSXOperationCheck >> places: numbers in: aSheet do: aBlock [
	"The place in the middle, then others."

	| places |
	places := #( 2 4 1 3 5 ) collect: [ :each | numbers at: (numbers size * each // 6 max: 1) ] as: OrderedCollection.
	^ places removeDuplicates collect: [ :each |
			  {
				  aSheet.
				  each.
				  [ aBlock value: aSheet value: each ] } ]
]

{ #category : 'operations' }
XLSXOperationCheck >> rowsAddedIn: aWorkbook [

	^ self rowsIn: aWorkbook do: [ :sheet :row | sheet insertRows: 2 before: row ]
]

{ #category : 'private' }
XLSXOperationCheck >> rowsIn: aWorkbook do: aBlock [

	| sheet |
	sheet := aWorkbook sheets detect: [ :each | each rows isNotEmpty ] ifNone: [ ^ #(  ) ].
	^ self places: (sheet rows collect: [ :each | each number ] as: Array) in: sheet do: aBlock
]

{ #category : 'operations' }
XLSXOperationCheck >> rowsRemovedIn: aWorkbook [

	^ self rowsIn: aWorkbook do: [ :sheet :row | sheet removeRowsFrom: row to: row + 1 ]
]

{ #category : 'running' }
XLSXOperationCheck >> run [
	"An edit error or a wrong value is a fault here: a refusal does not come so far."

	self class kinds do: [ :each |
			kind := each.
			[ self runKind ]
				on: Error
				do: [ :error |
						(XLSXFormatError , XLSXUnsupportedFormatError , XLSXEncryptedFileError , XLSXDangerousFileError handles: error)
							ifTrue: [ self say: 'UNREADABLE' of: '' with: error messageText ]
							ifFalse: [
									self say: 'ERROR' of: '' with: ('{1}: {2}' format: {
												 error class name.
												 error messageText }) ] ] ]
]

{ #category : 'running' }
XLSXOperationCheck >> runKind [
	"Try one place after the other in the same workbook, until one works. After a refusal, a new workbook has to give the same bytes for what works, or for a new sheet when nothing does."

	| workbook attempts works control |
	workbook := XLSXWorkbook fromFile: file.
	attempts := self attemptsIn: workbook.
	attempts ifEmpty: [ ^ self say: 'NOTHING' of: '' with: '' ].
	works := (1 to: attempts size) detect: [ :each | self try: (attempts at: each) in: workbook ] ifNone: [ 0 ].
	works = 1 ifTrue: [ ^ self ].
	control := XLSXWorkbook fromFile: file.
	works = 0
		ifTrue: [
				{
					workbook.
					control } do: [ :each | each addSheetNamed: 'After the refusal' ] ]
		ifFalse: [ ((self attemptsIn: control) at: works) third value ].
	workbook bytes = control bytes ifFalse: [ self error: 'the refused edit changed what the next one writes' ]
]

{ #category : 'private' }
XLSXOperationCheck >> say: aWord of: aName with: anObject [
	"A formula in a reason can have more than one line."

	{
		file basename.
		kind.
		aWord.
		aName.
		anObject }
		do: [ :each | log nextPutAll: (each asString collect: [ :character | character max: Character space ]) ]
		separatedBy: [ log tab ].
	log lf
]

{ #category : 'initialization' }
XLSXOperationCheck >> setFolder: aFolder log: aStream file: aFileReference [

	folder := aFolder.
	log := aStream.
	file := aFileReference
]

{ #category : 'operations' }
XLSXOperationCheck >> sheetAddedIn: aWorkbook [

	^ { {
		  (aWorkbook sheets at: 1 ifAbsent: [ ^ #(  ) ]).
		  'Added & checked'.
		  [ (aWorkbook addSheetNamed: 'Added & checked') at: 'B2' put: 'edited & <saved>' ] } }
]

{ #category : 'operations' }
XLSXOperationCheck >> sheetMovedIn: aWorkbook [
	"The first sheet goes to the end, or the last one to the start."

	| sheets |
	sheets := aWorkbook allSheets.
	sheets size < 2 ifTrue: [ ^ #(  ) ].
	^ {
		  (sheets first -> sheets size).
		  (sheets last -> 1) } collect: [ :each |
			  {
				  each key.
				  each value.
				  [ aWorkbook moveSheet: each key to: each value ] } ]
]

{ #category : 'operations' }
XLSXOperationCheck >> sheetRemovedIn: aWorkbook [
	"The first sheet that nothing else uses."

	^ aWorkbook allSheets collect: [ :each |
			  {
				  each.
				  each part name.
				  [ aWorkbook removeSheet: each ] } ]
]

{ #category : 'operations' }
XLSXOperationCheck >> sheetRenamedIn: aWorkbook [
	"The new name needs quotes in a formula."

	| name |
	name := 'L''%C3%A9t%C3%A9 & 6' urlDecoded.
	^ aWorkbook allSheets collect: [ :each |
			  {
				  each.
				  name.
				  [ aWorkbook renameSheet: each to: name ] } ]
]

{ #category : 'operations' }
XLSXOperationCheck >> tableGrownIn: aWorkbook [

	^ aWorkbook sheets flatCollect: [ :sheet |
			  sheet tables collect: [ :each |
					  {
						  sheet.
						  each name.
						  [ each addRow: #( 'added' ) ] } ] ]
]

{ #category : 'running' }
XLSXOperationCheck >> try: anArray in: aWorkbook [
	"The array has a sheet, a place and a block that makes the edit. Answer whether it worked."

	| name |
	name := anArray first name.
	anArray third
		on: XLSXEditError
		do: [ :error |
				self
					say: 'REFUSED' of: name with: error messageText;
					checkNothingChangedIn: aWorkbook.
				^ false ].
	aWorkbook writeTo: folder / kind asString / file basename.
	self say: 'OK' of: name with: anArray second.
	^ true
]
