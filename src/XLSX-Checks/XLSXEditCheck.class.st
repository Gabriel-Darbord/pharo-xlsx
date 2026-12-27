"
I change one cell in the workbooks of a folder and write the copies, so that a script can see that they lost nothing. The file edits.tsv beside the copies says what I changed.
	XLSXEditCheck editFolder: '/tmp/workbooks' asFileReference to: '/tmp/edited' asFileReference
Each workbook has four copies: with a number, a string and a formula in a cell that was there, and with a string in a cell that was not. See XLSXOperationCheck for rows, columns, sheets and tables.
"
Class {
	#name : 'XLSXEditCheck',
	#superclass : 'Object',
	#instVars : [
		'folder',
		'log'
	],
	#category : 'XLSX-Checks-Checks',
	#package : 'XLSX-Checks',
	#tag : 'Checks'
}

{ #category : 'checking' }
XLSXEditCheck class >> editFolder: aFolder to: anotherFolder [

	#( number string formula added ) do: [ :each | (anotherFolder / each asString) ensureCreateDirectory ].
	(anotherFolder / 'edits.tsv')
		ensureDelete;
		writeStreamDo: [ :stream |
				| check |
				check := self new setFolder: anotherFolder log: stream.
				aFolder files select: [ :each | #( 'xlsx' 'xlsm' ) includes: each extension ] thenDo: [ :each | check editFile: each ] ]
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

{ #category : 'editing' }
XLSXEditCheck >> setFolder: aFolder log: aStream [

	folder := aFolder.
	log := aStream
]
