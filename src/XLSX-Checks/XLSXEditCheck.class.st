"
I change the workbooks of a folder and write the copies, so that a script can see that they lost nothing. A file beside the copies says what I changed.

	XLSXEditCheck editFolder: '/tmp/workbooks' asFileReference to: '/tmp/edited' asFileReference.
	XLSXEditCheck moveRowsIn: '/tmp/workbooks' asFileReference to: '/tmp/edited' asFileReference.
	XLSXEditCheck changeSheetsIn: '/tmp/workbooks' asFileReference to: '/tmp/edited' asFileReference

- #editFolder:to: changes one cell. Each workbook has four copies: with a number, a string and a formula in a cell that was there, and with a string in a cell that was not.
- #moveRowsIn:to: adds two rows in a copy, and removes two in another.
- #changeSheetsIn:to: adds a sheet in a copy, and removes one in another.
"
Class {
	#name : 'XLSXEditCheck',
	#superclass : 'Object',
	#instVars : [
		'folder',
		'log'
	],
	#category : 'XLSX-Checks',
	#package : 'XLSX-Checks'
}

{ #category : 'checking' }
XLSXEditCheck class >> changeSheetsIn: aFolder to: anotherFolder [
	"Add a sheet to each workbook, and remove one in another copy. The file sheets.tsv says which."

	self
		eachWorkbookIn: aFolder
		to: anotherFolder
		kinds: #( sheetAdded sheetRemoved )
		log: 'sheets.tsv'
		do: [ :check :file | check changeSheetsOf: file ]
]

{ #category : 'private' }
XLSXEditCheck class >> eachWorkbookIn: aFolder to: anotherFolder kinds: symbols log: aString do: aBlock [

	symbols do: [ :each | (anotherFolder / each asString) ensureCreateDirectory ].
	(anotherFolder / aString)
		ensureDelete;
		writeStreamDo: [ :stream |
				| check |
				check := self new setFolder: anotherFolder log: stream.
				aFolder files
					select: [ :each | #( 'xlsx' 'xlsm' ) includes: each extension ]
					thenDo: [ :each | aBlock value: check value: each ] ]
]

{ #category : 'checking' }
XLSXEditCheck class >> editFolder: aFolder to: anotherFolder [

	self
		eachWorkbookIn: aFolder
		to: anotherFolder
		kinds: #( number string formula added )
		log: 'edits.tsv'
		do: [ :check :file | check editFile: file ]
]

{ #category : 'checking' }
XLSXEditCheck class >> moveRowsIn: aFolder to: anotherFolder [
	"Add two rows in the middle of a sheet of each workbook, and remove two rows in another copy. The file rows.tsv says where, or why the library refused."

	self
		eachWorkbookIn: aFolder
		to: anotherFolder
		kinds: #( rowsAdded rowsRemoved )
		log: 'rows.tsv'
		do: [ :check :file | check moveRowsOf: file ]
]

{ #category : 'private' }
XLSXEditCheck >> addSheetTo: aFileReference [

	| workbook sheet |
	workbook := XLSXWorkbook fromFile: aFileReference.
	sheet := workbook addSheetNamed: 'Added & checked'.
	sheet at: 'B2' put: 'edited & <saved>'.
	workbook writeTo: folder / 'sheetAdded' / aFileReference basename.
	self line: {
			aFileReference basename.
			#sheetAdded.
			'OK'.
			sheet name.
			sheet part name }
]

{ #category : 'editing' }
XLSXEditCheck >> can: aReference changeIn: aSheet [

	^ [
		  aSheet checkFormulaAt: aReference.
		  true ]
		  on: XLSXEditError
		  do: [ false ]
]

{ #category : 'editing' }
XLSXEditCheck >> cellToEditIn: aWorkbook [
	"The cell in the middle of the first sheet that has cells free to change."

	aWorkbook sheets do: [ :sheet |
			| cells |
			cells := OrderedCollection new.
			sheet cellsDo: [ :each | cells size < 1000 ifTrue: [ cells add: each reference ] ].
			cells := cells select: [ :each | self can: each changeIn: sheet ].
			cells ifNotEmpty: [ ^ sheet cellAt: (cells at: cells size + 1 // 2) ] ].
	^ nil
]

{ #category : 'checking' }
XLSXEditCheck >> changeSheetsOf: aFileReference [

	self file: aFileReference kind: #sheetAdded do: [ self addSheetTo: aFileReference ].
	self file: aFileReference kind: #sheetRemoved do: [ self removeSheetOf: aFileReference ]
]

{ #category : 'editing' }
XLSXEditCheck >> edit: aFileReference kind: aSymbol with: aBlock [
	"A workbook without a cell gets one, but it has none to change."

	| workbook cell reference sheet |
	workbook := XLSXWorkbook fromFile: aFileReference.
	cell := self cellToEditIn: workbook.
	sheet := cell ifNil: [ workbook sheets at: 1 ifAbsent: [ nil ] ] ifNotNil: [ cell sheet ].
	(sheet isNil or: [ cell isNil and: [ aSymbol ~= #added ] ]) ifTrue: [
			^ self line: {
					  aFileReference basename.
					  aSymbol.
					  'NOCELL'.
					  ''.
					  '' } ].
	reference := cell ifNil: [ XLSXReference row: 1 column: 1 ] ifNotNil: [
			             aSymbol = #added
				             ifTrue: [ self freeAddressNear: cell ]
				             ifFalse: [ cell reference ] ].
	aBlock value: sheet value: reference.
	workbook writeTo: folder / aSymbol asString / aFileReference basename.
	self line: {
			aFileReference basename.
			aSymbol.
			'OK'.
			sheet part name.
			reference asString.
			sheet name }
]

{ #category : 'checking' }
XLSXEditCheck >> editFile: aFileReference [

	{
		(#number -> [ :sheet :address | sheet at: address put: 123456.75 ]).
		(#string -> [ :sheet :address | sheet at: address put: 'edited & <saved>' ]).
		(#formula -> [ :sheet :address | sheet at: address putFormula: 'SUM(1,2)*3' ]).
		(#added -> [ :sheet :address | sheet at: address put: 'edited & <saved>' ]) } do: [ :each |
		self file: aFileReference kind: each key do: [ self edit: aFileReference kind: each key with: each value ] ]
]

{ #category : 'private' }
XLSXEditCheck >> file: aFileReference kind: aSymbol do: aBlock [
	"An error is a line of the log."

	aBlock
		on: Error
		do: [ :error |
				self line: {
						aFileReference basename.
						aSymbol.
						'ERROR'.
						error class name.
						error messageText asString } ]
]

{ #category : 'editing' }
XLSXEditCheck >> freeAddressNear: aCell [
	"An address in the same row, after its last cell."

	aCell row cells last column + 2 to: XLSXReference maximumColumn do: [ :column |
			| reference |
			reference := XLSXReference row: aCell row number column: column.
			(self can: reference changeIn: aCell sheet) ifTrue: [ ^ reference ] ].
	^ XLSXReference row: XLSXReference maximumRow column: 1
]

{ #category : 'editing' }
XLSXEditCheck >> line: strings [

	strings do: [ :each | log nextPutAll: (each asString copyReplaceAll: String tab with: ' ') ] separatedBy: [ log tab ].
	log lf
]

{ #category : 'checking' }
XLSXEditCheck >> moveRowsOf: aFileReference [

	{
		(#rowsAdded -> [ :sheet :row | sheet insertRows: 2 before: row ]).
		(#rowsRemoved -> [ :sheet :row | sheet removeRowsFrom: row to: row + 1 ]) } do: [ :each |
		self file: aFileReference kind: each key do: [ self moveRowsOf: aFileReference kind: each key with: each value ] ]
]

{ #category : 'rows' }
XLSXEditCheck >> moveRowsOf: aFileReference kind: aSymbol with: aBlock [
	"A refused change must change nothing, so the next place is tried on the same workbook."

	| workbook sheet |
	workbook := XLSXWorkbook fromFile: aFileReference.
	sheet := workbook sheets detect: [ :each | each rows isNotEmpty ] ifNone: [
			         ^ self line: {
					           aFileReference basename.
					           aSymbol.
					           'NOROW'.
					           ''.
					           '' } ].
	(self rowsToTryIn: sheet) do: [ :row |
			[
				aBlock value: sheet value: row.
				workbook writeTo: folder / aSymbol asString / aFileReference basename.
				^ self line: {
						  aFileReference basename.
						  aSymbol.
						  'OK'.
						  sheet name.
						  row } ]
				on: XLSXEditError
				do: [ :error |
						self line: {
								aFileReference basename.
								aSymbol.
								'REFUSED'.
								sheet name.
								error messageText } ] ]
]

{ #category : 'private' }
XLSXEditCheck >> removeSheetOf: aFileReference [
	"Remove the first sheet that nothing else uses."

	| workbook reasons |
	workbook := XLSXWorkbook fromFile: aFileReference.
	reasons := OrderedCollection new.
	workbook allSheets do: [ :each |
			[
				workbook
					removeSheet: each;
					writeTo: folder / 'sheetRemoved' / aFileReference basename.
				^ self line: {
						  aFileReference basename.
						  #sheetRemoved.
						  'OK'.
						  each name.
						  each part name } ]
				on: XLSXEditError
				do: [ :error | reasons add: error messageText ] ].
	self line: {
			aFileReference basename.
			#sheetRemoved.
			'REFUSED'.
			reasons size.
			(reasons at: 1 ifAbsent: [ '' ]) }
]

{ #category : 'rows' }
XLSXEditCheck >> rowsToTryIn: aSheet [
	"The number of the row in the middle, then others."

	| size |
	size := aSheet rows size.
	^ (#( 2 4 1 3 5 ) collect: [ :each | (aSheet rows at: (size * each // 6 max: 1)) number ] as: OrderedCollection) removeDuplicates
]

{ #category : 'editing' }
XLSXEditCheck >> setFolder: aFolder log: aStream [

	folder := aFolder.
	log := aStream
]
