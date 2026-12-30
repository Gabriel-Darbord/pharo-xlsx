"
I am a row of a sheet with the cells that the file has. A cell without a value and without a style is usually not in the file.

	row number.	""from 1""
	row cells.
	row values.	""up to the last cell, with nil for the cells that are absent""
	row at: 2	""the value in the column B""
"
Class {
	#name : 'XLSXRow',
	#superclass : 'Object',
	#instVars : [
		'sheet',
		'number',
		'cells',
		'attributes',
		'start',
		'contentStart',
		'stop',
		'hasFormulas',
		'isChanged',
		'changedAttributes',
		'sourceNumber',
		'columnShifts',
		'removedRanges'
	],
	#category : 'XLSX-Model',
	#package : 'XLSX',
	#tag : 'Model'
}

{ #category : 'accessing' }
XLSXRow >> at: aColumn [
	"The value in this column, counted from 1, or nil."

	^ (self cellAt: aColumn) ifNotNil: [ :cell | cell value ]
]

{ #category : 'editing' }
XLSXRow >> at: aColumn put: anObject [
	"Put the value in the column, counted from 1. See XLSXSheet>>at:put:."

	sheet at: (XLSXReference row: number column: aColumn) put: anObject.
	^ anObject
]

{ #category : 'accessing' }
XLSXRow >> attributeAt: aSymbol [
	"What the file says of the row with this word, or nil. For example ht is the height."

	^ attributes detect: [ :each | each key == aSymbol ] ifFound: [ :each | each value ] ifNone: [ nil ]
]

{ #category : 'editing' }
XLSXRow >> attributeAt: aSymbol put: anObject [
	"Give the row an attribute of the format, such as ht, or remove it with nil."

	| wasHidden |
	self beChanged.
	wasHidden := self isHidden.
	attributes := attributes reject: [ :each | each key == aSymbol ].
	anObject ifNotNil: [ attributes := attributes , { (aSymbol -> anObject asString) } ].
	changedAttributes := (changedAttributes ifNil: [ Set new ])
		                     add: aSymbol;
		                     yourself.
	self isHidden = wasHidden ifFalse: [ sheet workbook rowToggled: self ]
]

{ #category : 'accessing' }
XLSXRow >> attributes [
	^ attributes
]

{ #category : 'editing' }
XLSXRow >> beChanged [

	self isInSheet ifFalse: [
			XLSXEditError signal:
				'The row {1} was read without being kept. Edit the cells of the sheet, with #at:put:, or ask the sheet for its #rows.' ].
	isChanged := true.
	sheet beChanged
]

{ #category : 'accessing' }
XLSXRow >> cellAt: aColumn [
	"The cell in this column, counted from 1, or nil when the file has none."

	| all low high middle cell |
	all := self cells.
	low := 1.
	high := all size.
	[ low <= high ] whileTrue: [
			middle := low + high // 2.
			cell := all at: middle.
			cell column = aColumn ifTrue: [ ^ cell ].
			cell column < aColumn
				ifTrue: [ low := middle + 1 ]
				ifFalse: [ high := middle - 1 ] ].
	^ nil
]

{ #category : 'editing' }
XLSXRow >> cellToEditAt: aColumn [
	"The cell in this column. It is added when the file has none, with the style of the row or of the column."

	| cell index |
	(self cellAt: aColumn) ifNotNil: [ :found | ^ found ].
	self beChanged.
	cell := XLSXCell new.
	cell setRow: self column: aColumn.
	cell type: #n style: self styleIndexForNewCells.
	cell styleIndex = 0 ifTrue: [ cell type: #n style: (sheet styleIndexOfColumn: aColumn) ].
	index := cells findFirst: [ :each | each column > aColumn ].
	cells := index = 0
		         ifTrue: [ cells , { cell } ]
		         ifFalse: [ (cells first: index - 1) , { cell } , (cells allButFirst: index - 1) ].
	sheet cellAdded: cell reference.
	^ cell
]

{ #category : 'accessing' }
XLSXRow >> cells [
	"The cells that the file has, from left to right. A row of a sheet in memory reads its cells when they are asked for."

	^ cells ifNil: [ cells := self cellsToWrite ]
]

{ #category : 'initialization' }
XLSXRow >> cells: aCollection [

	cells := aCollection
]

{ #category : 'accessing' }
XLSXRow >> cellsToWrite [
	"My cells, without keeping them when nobody changed one."

	^ cells ifNil: [ self readCells ]
]

{ #category : 'accessing' }
XLSXRow >> changedAttributes [

	^ changedAttributes ifNil: [ #(  ) ]
]

{ #category : 'moving' }
XLSXRow >> columnShifts [
	"The moves of columns since the file was read. A cell that nobody asked for makes them when it is read."

	^ columnShifts ifNil: [ #(  ) ]
]

{ #category : 'accessing' }
XLSXRow >> contentStart [
	^ contentStart
]

{ #category : 'accessing' }
XLSXRow >> formulaCellsDo: aBlock [
	"The cells are not kept when the row did not keep them before."

	hasFormulas ifFalse: [ ^ self ].
	self cellsToWrite select: [ :each | each hasFormula ] thenDo: aBlock
]

{ #category : 'testing' }
XLSXRow >> hasFormulas [

	^ hasFormulas
]

{ #category : 'initialization' }
XLSXRow >> hasFormulas: aBoolean [

	hasFormulas := aBoolean
]

{ #category : 'testing' }
XLSXRow >> hasNewAddresses [
	"Whether my cells have another address than in the file."

	^ self isMoved or: [ columnShifts isNotNil ]
]

{ #category : 'testing' }
XLSXRow >> hasResultsFrom: aColumn to: anotherColumn [
	"Whether each of these cells has a value."

	^ (aColumn to: anotherColumn) allSatisfy: [ :column |
		  (self cellAt: column) ifNil: [ false ] ifNotNil: [ :cell | cell hasResult ] ]
]

{ #category : 'accessing' }
XLSXRow >> height [
	"The height in points, or nil when it is the usual one."

	^ (self attributeAt: #ht) ifNotNil: [ :string | XLSXNumberParser numberFrom: string ]
]

{ #category : 'testing' }
XLSXRow >> isChanged [

	^ isChanged or: [ self hasNewAddresses ]
]

{ #category : 'testing' }
XLSXRow >> isHidden [

	^ #( '1' 'true' ) includes: (self attributeAt: #hidden)
]

{ #category : 'testing' }
XLSXRow >> isInSheet [
	"A row that #rowsDo: gave is not kept, so changing it would be lost."

	^ sheet isLoaded and: [ (sheet rowAt: number) == self ]
]

{ #category : 'testing' }
XLSXRow >> isMoved [

	^ number ~= sourceNumber
]

{ #category : 'testing' }
XLSXRow >> isNew [
	"Whether the file does not have me yet."

	^ start isNil
]

{ #category : 'accessing' }
XLSXRow >> lastColumn [
	"The column of my last cell, or 0."

	^ self cellsToWrite ifEmpty: [ 0 ] ifNotEmpty: [ :all | all last column ]
]

{ #category : 'moving' }
XLSXRow >> move: someCells by: aShift [

	^ someCells select: [ :each | (aShift placeOf: each column) isNotNil ] thenCollect: [ :each |
			  each
				  column: (aShift placeOf: each column);
				  yourself ]
]

{ #category : 'moving' }
XLSXRow >> noteRemoved: someCells [
	"The writer leaves out these bytes of the file."

	removedRanges := self removedRanges , (someCells reject: [ :each | each isNew ] thenCollect: [ :each |
			                  {
				                  (start + each start).
				                  (start + each stop) } ])
]

{ #category : 'accessing' }
XLSXRow >> number [
	^ number
]

{ #category : 'private' }
XLSXRow >> number: anInteger [
	"The sheet moves me, with my cells."

	number := anInteger
]

{ #category : 'printing' }
XLSXRow >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: number;
		nextPut: $)
]

{ #category : 'private' }
XLSXRow >> readCells [
	"The file has the cells where they were before their columns moved."

	^ self columnShifts inject: (sheet readCellsOf: self) into: [ :all :each | self move: all by: each ]
]

{ #category : 'initialization' }
XLSXRow >> readFrom: aScanner [
	"Take my place and what the file says of me. The number is known already, and the spans are only a hint for Excel."

	start := aScanner start.
	contentStart := aScanner stop.
	1 to: aScanner attributeCount do: [ :index |
			| name |
			name := (aScanner attributeNameAt: index) localName.
			(name == #r or: [ name == #spans ]) ifFalse: [
				attributes := attributes , { (name -> (aScanner attributeValueAt: index)) } ] ]
]

{ #category : 'accessing' }
XLSXRow >> removedRanges [
	"Where the source has the cells that were taken away."

	^ removedRanges ifNil: [ #(  ) ]
]

{ #category : 'initialization' }
XLSXRow >> setSheet: aSheet number: anInteger [

	sheet := aSheet.
	number := sourceNumber := anInteger.
	attributes := #(  ).
	hasFormulas := isChanged := false
]

{ #category : 'accessing' }
XLSXRow >> sheet [
	^ sheet
]

{ #category : 'moving' }
XLSXRow >> shiftColumns: aShift [
	"Take the cells away that are lost, and give the others their new columns."

	| all kept |
	all := self cellsToWrite.
	(all isEmpty or: [ all last column < aShift first ]) ifTrue: [ ^ self ].
	self noteRemoved: (all select: [ :each | (aShift placeOf: each column) isNil ]).
	kept := self move: all by: aShift.
	cells ifNotNil: [ cells := kept ].
	columnShifts := self columnShifts , { aShift }
]

{ #category : 'accessing' }
XLSXRow >> sourceNumber [
	"The number that I had in the file, which my cells still have there."

	^ sourceNumber
]

{ #category : 'accessing' }
XLSXRow >> start [
	^ start
]

{ #category : 'accessing' }
XLSXRow >> stop [
	^ stop
]

{ #category : 'initialization' }
XLSXRow >> stop: anOffset [

	stop := anOffset
]

{ #category : 'private' }
XLSXRow >> styleIndexForNewCells [

	(#( '1' 'true' ) includes: (self attributeAt: #customFormat)) ifFalse: [ ^ 0 ].
	^ (XLSXNumberParser numberFrom: ((self attributeAt: #s) ifNil: [ '0' ])) ifNil: [ 0 ]
]

{ #category : 'accessing' }
XLSXRow >> values [
	"The values up to the last cell of the row, with nil for the cells that the file does not have."

	| values |
	self cells ifEmpty: [ ^ #(  ) ].
	values := Array new: self cells last column.
	self cells do: [ :each | values at: each column put: each value ].
	^ values
]
