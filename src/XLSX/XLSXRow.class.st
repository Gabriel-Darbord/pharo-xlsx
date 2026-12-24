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
		'isNumbered',
		'hasNumberedCells'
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

{ #category : 'accessing' }
XLSXRow >> attributeAt: aSymbol [
	"What the file says of the row with this word, or nil. For example ht is the height."

	^ attributes detect: [ :each | each key == aSymbol ] ifFound: [ :each | each value ] ifNone: [ nil ]
]

{ #category : 'accessing' }
XLSXRow >> attributes [
	^ attributes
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

{ #category : 'accessing' }
XLSXRow >> cells [
	"The cells that the file has, from left to right. A row of a sheet in memory reads its cells when they are asked for."

	^ cells ifNil: [ cells := sheet readCellsOf: self ]
]

{ #category : 'initialization' }
XLSXRow >> cells: aCollection [

	cells := aCollection
]

{ #category : 'accessing' }
XLSXRow >> contentStart [
	^ contentStart
]

{ #category : 'testing' }
XLSXRow >> hasFormulas [

	^ hasFormulas
]

{ #category : 'initialization' }
XLSXRow >> hasFormulas: aBoolean [

	hasFormulas := aBoolean
]

{ #category : 'initialization' }
XLSXRow >> hasNumberedCells: aBoolean [

	hasNumberedCells := aBoolean
]

{ #category : 'accessing' }
XLSXRow >> height [
	"The height in points, or nil when it is the usual one."

	^ (self attributeAt: #ht) ifNotNil: [ :string | XLSXNumberParser numberFrom: string ]
]

{ #category : 'testing' }
XLSXRow >> isHidden [

	^ #( '1' 'true' ) includes: (self attributeAt: #hidden)
]

{ #category : 'accessing' }
XLSXRow >> number [
	^ number
]

{ #category : 'printing' }
XLSXRow >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: number;
		nextPut: $)
]

{ #category : 'initialization' }
XLSXRow >> readFrom: aScanner [
	"Take my place and what the file says of me. The number is known already, and the spans are only a hint for Excel."

	start := aScanner start.
	contentStart := aScanner stop.
	isNumbered := false.
	1 to: aScanner attributeCount do: [ :index |
			| name |
			name := (aScanner attributeNameAt: index) localName.
			name == #r
				ifTrue: [ isNumbered := true ]
				ifFalse: [ name == #spans ifFalse: [ attributes := attributes , { (name -> (aScanner attributeValueAt: index)) } ] ] ]
]

{ #category : 'initialization' }
XLSXRow >> setSheet: aSheet number: anInteger [

	sheet := aSheet.
	number := anInteger.
	attributes := #(  ).
	hasFormulas := false.
	isNumbered := hasNumberedCells := true
]

{ #category : 'accessing' }
XLSXRow >> sheet [
	^ sheet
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

{ #category : 'accessing' }
XLSXRow >> values [
	"The values up to the last cell of the row, with nil for the cells that the file does not have."

	| values |
	self cells ifEmpty: [ ^ #(  ) ].
	values := Array new: self cells last column.
	self cells do: [ :each | values at: each column put: each value ].
	^ values
]
