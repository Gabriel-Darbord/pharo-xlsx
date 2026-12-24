"
I am a sheet of a workbook. I give the values of my cells by their address, or row after row.

	sheet at: 'B2'.	""the value: a number, a string, a boolean, a date, nil...""
	sheet cellAt: 'B2'.	""the cell, which knows its formula and its style too""
	sheet rowsDo: [ :row | row values ]	""this does not keep the rows in memory""
"
Class {
	#name : 'XLSXSheet',
	#superclass : 'Object',
	#instVars : [
		'workbook',
		'part',
		'rows',
		'name',
		'identifier',
		'relationship',
		'state',
		'source',
		'frame',
		'sharedFormulas',
		'relationshipId'
	],
	#category : 'XLSX-Model',
	#package : 'XLSX',
	#tag : 'Model'
}

{ #category : 'accessing' }
XLSXSheet >> at: anAddress [
	"The value of the cell, or nil when it is empty."

	^ (self cellAt: anAddress) ifNotNil: [ :cell | cell value ]
]

{ #category : 'accessing' }
XLSXSheet >> cellAt: anAddress [
	"The cell, or nil when the file has none there. The address is a string such as 'B2', or a point such as 2@2."

	| reference |
	reference := XLSXReference from: anAddress.
	^ (self rowAt: reference row) ifNotNil: [ :row | row cellAt: reference column ]
]

{ #category : 'enumerating' }
XLSXSheet >> cellsDo: aBlock [

	self rowsDo: [ :row | row cells do: aBlock ]
]

{ #category : 'accessing' }
XLSXSheet >> formulaAt: anAddress [
	"The formula of the cell without the equals sign, or nil when it has none."

	^ (self cellAt: anAddress) ifNotNil: [ :cell | cell formula ]
]

{ #category : 'accessing' }
XLSXSheet >> frame [
	"The XML of the sheet without its rows: what I say of columns, merged cells, links and the rest."

	rows ifNil: [ self load ].
	^ frame
]

{ #category : 'private' }
XLSXSheet >> frameWithout: start to: stop [
	"The document without the XML of its rows. The places are nil when the sheet has no element for rows."

	^ XLSXDocument
		  on: (start ifNil: [ source ] ifNotNil: [ (source first: start) , (source allButFirst: stop) ])
		  limits: workbook package limits
		  source: part name
]

{ #category : 'accessing' }
XLSXSheet >> identifier [
	^ identifier
]

{ #category : 'private' }
XLSXSheet >> indexOfRow: anInteger [
	"The place of the row in the list, or the place where it would be, as a negative number."

	| all low high middle number |
	all := self rows.
	low := 1.
	high := all size.
	[ low <= high ] whileTrue: [
			middle := low + high // 2.
			number := (all at: middle) number.
			number = anInteger ifTrue: [ ^ middle ].
			number < anInteger
				ifTrue: [ low := middle + 1 ]
				ifFalse: [ high := middle - 1 ] ].
	^ low negated
]

{ #category : 'testing' }
XLSXSheet >> isHidden [
	"A hidden sheet may be shown again in Excel, but a very hidden one only by a macro."

	^ state ~= #visible
]

{ #category : 'testing' }
XLSXSheet >> isVeryHidden [

	^ state = #veryHidden
]

{ #category : 'testing' }
XLSXSheet >> isWorksheet [
	"Whether I hold cells, and not only a chart, a dialog or a macro. A sheet whose part the file lost is taken for one with cells."

	relationshipId isEmpty ifTrue: [ ^ false ].
	^ relationship isNil or: [ relationship type = 'worksheet' ]
]

{ #category : 'private' }
XLSXSheet >> load [

	| read reader |
	read := OrderedCollection new.
	self isWorksheet ifTrue: [
			source := XLSXXMLScanner utf8From: self part contents.
			reader := XLSXSheetReader new setSheet: self scanner: (part scannerOn: source).
			reader placesDo: [ :row | read add: row ].
			frame := self frameWithout: reader contentStart to: reader contentStop ].
	rows := read
]

{ #category : 'accessing' }
XLSXSheet >> mergedAreaAt: anAddress [
	"The merged area that the cell belongs to, or nil."

	| reference |
	reference := XLSXReference from: anAddress.
	^ self mergedAreas detect: [ :each | each includesRow: reference row column: reference column ] ifNone: [ nil ]
]

{ #category : 'accessing' }
XLSXSheet >> mergedAreas [
	"The areas whose cells are shown as one. Only their first cell has a value."

	self isWorksheet ifFalse: [ ^ #(  ) ].
	^ (self frame root elementsAt: #mergeCells named: #mergeCell) collect: [ :each |
			  XLSXArea from: (each attributeAt: #ref ifAbsent: [ '' ]) ifInvalid: [
					  XLSXFormatError signal: ('The sheet {1} merges the area {2}, which is not possible.' format: {
								   name printString.
								   (each attributeAt: #ref) printString }) ] ]
]

{ #category : 'accessing' }
XLSXSheet >> name [
	^ name
]

{ #category : 'accessing' }
XLSXSheet >> part [

	^ part ifNil: [
			  part := relationship ifNotNil: [ relationship part ].
			  part ifNil: [
				  XLSXFormatError signal: ('The workbook names the sheet {1}, but the file has no part for it.' format: { name printString }) ].
			  part ]
]

{ #category : 'printing' }
XLSXSheet >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: name;
		nextPut: $)
]

{ #category : 'private' }
XLSXSheet >> readCellsOf: aRow [

	^ XLSXSheetReader cellsOf: aRow from: (source copyFrom: aRow start + 1 to: aRow stop)
]

{ #category : 'accessing' }
XLSXSheet >> relationship [
	^ relationship
]

{ #category : 'accessing' }
XLSXSheet >> rowAt: anInteger [
	"The row with this number, from 1, or nil when the file has none."

	| index |
	index := self indexOfRow: anInteger.
	^ index > 0 ifTrue: [ rows at: index ]
]

{ #category : 'accessing' }
XLSXSheet >> rows [
	"The rows that the file has. This keeps the XML of the sheet in memory, but #rowsDo: does not."

	rows ifNil: [ self load ].
	^ rows
]

{ #category : 'enumerating' }
XLSXSheet >> rowsDo: aBlock [

	rows ifNotNil: [ ^ rows do: aBlock ].
	self isWorksheet ifTrue: [ (XLSXSheetReader on: self) rowsDo: aBlock ]
]

{ #category : 'initialization' }
XLSXSheet >> setWorkbook: aWorkbook element: anElement [

	workbook := aWorkbook.
	name := anElement attributeAt: #name ifAbsent: [ '' ].
	identifier := anElement integerAt: #sheetId.
	state := (anElement attributeAt: #state ifAbsent: [ 'visible' ]) asSymbol.
	relationshipId := (anElement prefixedAttributeAt: #id) ifNil: [ '' ].
	relationship := workbook part relationships at: relationshipId
]

{ #category : 'accessing' }
XLSXSheet >> sharedFormulas [
	"The formulas that several cells share, by their number."

	^ sharedFormulas ifNil: [ sharedFormulas := Dictionary new ]
]

{ #category : 'accessing' }
XLSXSheet >> state [
	"Either #visible, #hidden or #veryHidden."

	^ state
]

{ #category : 'accessing' }
XLSXSheet >> workbook [
	^ workbook
]
