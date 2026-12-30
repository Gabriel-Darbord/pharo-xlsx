"
I read the rows of a sheet one after the other, and keep none. This is what XLSXSheet>>#rowsDo: uses.

	(XLSXSheetReader on: sheet) rowsDo: [ :row | Transcript show: row values printString; cr ]
"
Class {
	#name : 'XLSXSheetReader',
	#superclass : 'Object',
	#instVars : [
		'sheet',
		'scanner',
		'sharedFormulas',
		'cells',
		'rowNumber',
		'contentStart',
		'contentStop'
	],
	#classInstVars : [
		'types'
	],
	#category : 'XLSX-Reading',
	#package : 'XLSX',
	#tag : 'Reading'
}

{ #category : 'reading' }
XLSXSheetReader class >> cellsOf: aRow from: aByteArray [
	"The cells of one row, from the XML of the row alone."

	| scanner |
	scanner := aRow sheet part scannerOn: aByteArray.
	scanner next.
	^ (self new setSheet: aRow sheet scanner: scanner) readCellsOf: aRow
]

{ #category : 'instance creation' }
XLSXSheetReader class >> on: aSheet [
	"Read the sheet from the start of its part."

	^ self new setSheet: aSheet scanner: aSheet part scanner
]

{ #category : 'accessing' }
XLSXSheetReader class >> types [
	"The types that a cell may have: a shared string, the string of a formula, a string in the cell, a boolean, an error, a number and a date."

	^ types ifNil: [
			  types := Dictionary new.
			  #( #s #str #inlineStr #b #e #n #d ) do: [ :each | types at: each asString put: each ].
			  types ]
]

{ #category : 'private' }
XLSXSheetReader >> columnAfter: aColumn [
	"The column of the cell that just started. A cell without an address follows the one before it."

	| column |
	column := scanner columnAttributeAt: #r.
	column ifNil: [
			aColumn = XLSXReference maximumColumn ifTrue: [ self signalBadCell: 'after the last column' ].
			^ aColumn + 1 ].
	(column > aColumn and: [ scanner rowOfAddress = rowNumber ]) ifFalse: [ self signalBadCell: (scanner attributeAt: #r) ].
	^ column
]

{ #category : 'accessing' }
XLSXSheetReader >> contentStart [
	^ contentStart
]

{ #category : 'accessing' }
XLSXSheetReader >> contentStop [
	^ contentStop
]

{ #category : 'reading' }
XLSXSheetReader >> goToEnd [
	"Read the rest, to be sure that it is well formed."

	[ scanner next isNil ] whileFalse
]

{ #category : 'reading' }
XLSXSheetReader >> goToRows [
	"Go to the element with the rows. Answer whether the sheet has one."

	[ scanner next isNil ] whileFalse: [ (scanner kind == #start and: [ scanner name == #sheetData ]) ifTrue: [ ^ true ] ].
	^ false
]

{ #category : 'reading' }
XLSXSheetReader >> placesDo: aBlock [
	"Evaluate the block with each row, without its cells, but with its place in the bytes. The formulas that cells share are kept."

	self rowsDo: aBlock reading: [ :row | self skipCellsOf: row ]
]

{ #category : 'private' }
XLSXSheetReader >> readCellOf: aRow column: aColumn [

	| cell name |
	cell := XLSXCell new.
	cell setRow: aRow column: aColumn.
	scanner attributeCount > 0 ifTrue: [ cell type: self readType style: ((scanner integerAttributeAt: #s) ifNil: [ 0 ]) ].
	cell start: scanner start.
	[ scanner next == #end and: [ scanner name == #c ] ] whileFalse: [
			scanner kind == #start ifTrue: [
					name := scanner name.
					name == #v
						ifTrue: [ cell text: scanner nextText ]
						ifFalse: [
								name == #f
									ifTrue: [
											aRow hasFormulas: true.
											cell formulaObject: (self readFormulaAt: (XLSXReference row: aRow number column: aColumn)) ]
									ifFalse: [
											name == #is
												ifTrue: [ cell text: scanner nextRichText ]
												ifFalse: [ scanner skipElement ] ] ] ] ].
	cell stop: scanner stop.
	^ cell
]

{ #category : 'reading' }
XLSXSheetReader >> readCellsOf: aRow [
	"Read up to the end of the row that just started. The addresses in the file have the number that the row had there."

	| column |
	rowNumber := aRow sourceNumber.
	column := 0.
	cells reset.
	[ scanner next == #end and: [ scanner name == #row ] ] whileFalse: [
			scanner kind == #start ifTrue: [
					scanner name == #c
						ifTrue: [
								column := self columnAfter: column.
								cells addLast: (self readCellOf: aRow column: column) ]
						ifFalse: [ scanner skipElement ] ] ].
	^ cells asArray
]

{ #category : 'private' }
XLSXSheetReader >> readFormulaAt: aReference [

	| kind area index formula |
	scanner attributeCount = 0 ifTrue: [ ^ XLSXFormula text: scanner nextText ].
	kind := ((scanner attributeAt: #t) ifNil: [ 'normal' ]) asSymbol.
	area := (scanner attributeAt: #ref) ifNotNil: [ :string | XLSXArea from: string ifInvalid: [ nil ] ].
	index := scanner integerAttributeAt: #si.
	formula := XLSXFormula new
		           setKind: kind
		           text: scanner nextText
		           area: area
		           sharedIndex: index.
	^ formula isShared
		  ifTrue: [ self shareFormula: formula at: aReference ]
		  ifFalse: [ formula ]
]

{ #category : 'private' }
XLSXSheetReader >> readRow [
	"The row that just started. A row without a number follows the one before it."

	| number |
	number := scanner integerAttributeAt: #r.
	(number isNil and: [ (scanner attributeAt: #r) isNotNil ]) ifTrue: [ self signalBadRow: (scanner attributeAt: #r) ].
	number ifNil: [ number := rowNumber + 1 ].
	(number > rowNumber and: [ number <= XLSXReference maximumRow ]) ifFalse: [ self signalBadRow: number ].
	rowNumber := number.
	^ XLSXRow new
		  setSheet: sheet number: number;
		  readFrom: scanner
]

{ #category : 'private' }
XLSXSheetReader >> readType [
	"A type that the format does not have stays a string. The cell signals an error when its value is asked for."

	| type |
	type := (scanner attributeAt: #t) ifNil: [ ^ #n ].
	^ self class types at: type ifAbsent: [ type ]
]

{ #category : 'reading' }
XLSXSheetReader >> rowsDo: aBlock [
	"Evaluate the block with each row and its cells."

	self rowsDo: aBlock reading: [ :row | row cells: (self readCellsOf: row) ]
]

{ #category : 'private' }
XLSXSheetReader >> rowsDo: aBlock reading: anotherBlock [

	self goToRows ifFalse: [ ^ self ].
	contentStart := scanner stop.
	[ scanner next == #end and: [ scanner name == #sheetData ] ] whileFalse: [
			scanner kind == #start ifTrue: [
					scanner name == #row
						ifTrue: [
								| row |
								row := self readRow.
								anotherBlock value: row.
								row stop: scanner stop.
								aBlock value: row ]
						ifFalse: [ scanner skipElement ] ] ].
	contentStop := scanner start
]

{ #category : 'initialization' }
XLSXSheetReader >> setSheet: aSheet scanner: aScanner [

	sheet := aSheet.
	scanner := aScanner.
	sharedFormulas := aSheet sharedFormulas.
	cells := OrderedCollection new.
	rowNumber := 0
]

{ #category : 'private' }
XLSXSheetReader >> shareFormula: aFormula at: aReference [
	"The first cell gives the formula to the others. It is the same object each time the cell is read, since it knows the cells that share it."

	aFormula isMaster ifFalse: [
			| master |
			master := sharedFormulas formulaWithIndex: aFormula sharedIndex for: aReference.
			master ifNotNil: [ master addFollowerAt: aReference ].
			^ aFormula setMaster: master ].
	(sharedFormulas formulaWithIndex: aFormula sharedIndex at: aReference) ifNotNil: [ :known | ^ known ].
	aFormula setCell: aReference.
	^ sharedFormulas add: aFormula
]

{ #category : 'signalling' }
XLSXSheetReader >> signalBadCell: aString [

	XLSXFormatError signal: ('{1}: a cell of the row {2} has the wrong address {3}.' format: {
				 sheet part name.
				 rowNumber.
				 aString })
]

{ #category : 'signalling' }
XLSXSheetReader >> signalBadRow: anObject [

	XLSXFormatError signal: ('{1}: the row {2} is not possible after the row {3}.' format: {
				 sheet part name.
				 anObject asString.
				 rowNumber })
]

{ #category : 'private' }
XLSXSheetReader >> skipCellsOf: aRow [
	"Go to the end of the row, and keep the formulas that other cells share, the areas of the array formulas and the last column."

	| column |
	column := 0.
	[ scanner next == #end and: [ scanner name == #row ] ] whileFalse: [
			scanner kind == #start ifTrue: [
					scanner name == #c ifTrue: [ column := self columnAfter: column ].
					scanner name == #f ifTrue: [
							aRow hasFormulas: true.
							(scanner attributeCount > 0 and: [ (scanner attributeAt: #t) isNotNil ]) ifTrue: [
									| formula |
									formula := self readFormulaAt: (XLSXReference row: aRow number column: column).
									formula coversOtherCells ifTrue: [ sheet addArrayArea: formula area ] ] ] ] ].
	sheet noteColumn: column
]
