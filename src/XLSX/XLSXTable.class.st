"
I am a table of a sheet: an area with a name, whose columns have names.

	table := sheet tables first.
	table name.
	table area.
	table columnNames
"
Class {
	#name : 'XLSXTable',
	#superclass : 'Object',
	#instVars : [
		'sheet',
		'part'
	],
	#category : 'XLSX-Model',
	#package : 'XLSX',
	#tag : 'Model'
}

{ #category : 'editing' }
XLSXTable >> addDictionaries: aCollection [
	"Add a row for each dictionary, whose keys are names of columns. A column without a key stays empty, or gets its formula. See #addRows:."

	| names |
	names := self columnNames.
	self addRows: (aCollection collect: [ :each |
				 | row |
				 row := Array new: names size.
				 each keysAndValuesDo: [ :key :value |
						 row
							 at: (names indexOf: key asString ifAbsent: [
										  XLSXValueError signal: ('The table {1} has no column with the name {2}.' format: {
													   self name printString.
													   key printString }) ])
							 put: value ].
				 row ])
]

{ #category : 'editing' }
XLSXTable >> addRow: values [
	"See #addRows:. To add many rows, that message is much faster than this one for each."

	self addRows: { values }
]

{ #category : 'editing' }
XLSXTable >> addRows: aCollection [
	"Add a row at the end of the data for each collection of values, from the first column of the table. A nil leaves a cell empty, or gives it the formula of its column. The new cells have the styles of the last row. A chart, a rule or a formula that uses all the rows of the table uses the new ones too. An error is signaled, and nothing changes, when something cannot follow."

	aCollection ifEmpty: [ ^ self ].
	(self planToAddRows: aCollection) run
]

{ #category : 'accessing' }
XLSXTable >> area [
	"The cells of the table, with its headers and its totals."

	| string |
	string := self root attributeAt: #ref ifAbsent: [ '' ].
	^ XLSXArea from: string ifInvalid: [
			  XLSXFormatError signal: ('{1}: the table has the area {2}, which is not possible.' format: {
						   part name.
						   string printString }) ]
]

{ #category : 'checking' }
XLSXTable >> checkContent: aContent at: aReference [
	"The headers of a table are also the names of its columns: a header is a string that no other column has."

	| index names |
	self checkIsNoTotalAt: aReference.
	(self isHeaderAt: aReference) ifFalse: [
			aContent isEmpty ifFalse: [ self dataPutAt: aReference ].
			^ self ].
	(aContent type == #inlineStr and: [ aContent text isNotEmpty ]) ifFalse: [
		self signalBadHeaderAt: aReference because: 'it has to be a string' ].
	index := aReference column - self area firstColumn + 1.
	names := self columnElements collect: [ :each | each attributeAt: #name ifAbsent: [ '' ] ].
	(names at: index ifAbsent: [ ^ self ]) = aContent text ifTrue: [ ^ self ].
	names withIndexDo: [ :each :position |
			(position ~= index and: [ each isSameXLSXNameAs: aContent text ]) ifTrue: [
				self signalBadHeaderAt: aReference because: 'another column of the table has this name' ] ].
	self renameColumn: index to: aContent text
]

{ #category : 'checking' }
XLSXTable >> checkFormulaAt: aReference [

	(self isHeaderAt: aReference) ifTrue: [ self signalBadHeaderAt: aReference because: 'it cannot be a formula' ].
	self checkIsNoTotalAt: aReference.
	self dataPutAt: aReference
]

{ #category : 'checking' }
XLSXTable >> checkIsNoTotalAt: aReference [

	(self isTotalAt: aReference) ifTrue: [
			XLSXEditError signal: ('{1} is in the row of the totals of the table {2}, which this library does not change.' format: {
						 aReference.
						 self name printString }) ]
]

{ #category : 'private' }
XLSXTable >> columnElements [

	^ self root elementsAt: #tableColumns named: #tableColumn
]

{ #category : 'accessing' }
XLSXTable >> columnNames [

	^ self columnElements collect: [ :each | XLSXEscapes decode: (each attributeAt: #name ifAbsent: [ '' ]) ] as: Array
]

{ #category : 'accessing' }
XLSXTable >> dataArea [
	"The cells without the headers and the totals."

	| area first last |
	area := self area.
	first := area firstRow + (self root integerAt: #headerRowCount ifAbsent: [ 1 ]).
	last := area lastRow - (self root integerAt: #totalsRowCount ifAbsent: [ 0 ]).
	first <= last ifFalse: [
		XLSXFormatError signal: ('{1}: the table has no rows between its headers and its totals.' format: { part name }) ].
	^ area withRowsFrom: first to: last
]

{ #category : 'editing' }
XLSXTable >> dataPutAt: aReference [
	"The cell, which is no header and no total, gets a value or a formula."

	(self showsBlankRow and: [ self area includesRow: aReference row column: aReference column ]) ifTrue: [ self forgetBlankRow ]
]

{ #category : 'editing' }
XLSXTable >> forgetBlankRow [
	"From here on the row is one as the others."

	#( insertRow insertRowShift ) do: [ :each | part document removeAttribute: each of: self root ]
]

{ #category : 'private' }
XLSXTable >> formulaElements [
	"The formulas that Excel writes in the new rows of the table and in its totals."

	^ self columnElements flatCollect: [ :column |
		  column elements select: [ :each | #( calculatedColumnFormula totalsRowFormula ) includes: each name ] ]
]

{ #category : 'testing' }
XLSXTable >> hasHeaders [

	^ (self root integerAt: #headerRowCount ifAbsent: [ 1 ]) > 0
]

{ #category : 'testing' }
XLSXTable >> hasNoData [
	"Whether the blank row that Excel shows is still blank."

	| area |
	self showsBlankRow ifFalse: [ ^ false ].
	area := self dataArea.
	area numberOfRows = 1 ifFalse: [ ^ false ].
	sheet cellsIn: area do: [ :each | each isEmpty ifFalse: [ ^ false ] ].
	^ true
]

{ #category : 'testing' }
XLSXTable >> hasTotals [

	^ (self root integerAt: #totalsRowCount ifAbsent: [ 0 ]) > 0
]

{ #category : 'testing' }
XLSXTable >> isFilledByExcel [
	"Whether the cells come from a database, a file or an XML map, which knows the columns too."

	^ (self root attributeAt: #tableType ifAbsent: [ 'worksheet' ]) ~= 'worksheet'
]

{ #category : 'testing' }
XLSXTable >> isHeaderAt: aReference [

	^ self hasHeaders and: [
		  aReference row = self area firstRow and: [ self area includesRow: aReference row column: aReference column ] ]
]

{ #category : 'testing' }
XLSXTable >> isTotalAt: aReference [

	^ self hasTotals and: [
		  aReference row = self area lastRow and: [ self area includesRow: aReference row column: aReference column ] ]
]

{ #category : 'accessing' }
XLSXTable >> name [
	"The name that formulas use."

	^ self root attributeAt: #displayName ifAbsent: [ self root attributeAt: #name ifAbsent: [ '' ] ]
]

{ #category : 'accessing' }
XLSXTable >> part [

	^ part
]

{ #category : 'editing' }
XLSXTable >> planToAddRows: aCollection [
	"The same edit as #addRows:, which says why it is not possible or which parts it changes, and is made only when it runs."

	aCollection ifEmpty: [ XLSXValueError signal: 'The number of rows to add must be 1 or more.' ].
	^ XLSXTableGrowthPlan for: self rows: aCollection
]

{ #category : 'printing' }
XLSXTable >> printOn: aStream [

	super printOn: aStream.
	part ifNil: [ ^ self ].
	aStream
		nextPut: $(;
		nextPutAll: self name;
		space;
		print: self area;
		nextPut: $)
]

{ #category : 'editing' }
XLSXTable >> renameColumn: anIndex to: anEncodedName [

	| element old |
	element := self columnElements at: anIndex.
	old := element attributeAt: #name.
	sheet workbook allFormulaTokensDo: [ :token |
			(token kind == #table and: [ token text asLowercase includesSubstring: old asLowercase ]) ifTrue: [
					XLSXEditError signal: ('The column {1} of the table {2} cannot have another name, because a formula uses it.' format: {
								 old printString.
								 self name printString }) ] ].
	part document setAttribute: #name of: element to: anEncodedName
]

{ #category : 'accessing' }
XLSXTable >> root [

	^ part document root
]

{ #category : 'initialization' }
XLSXTable >> setSheet: aSheet part: aPart [

	sheet := aSheet.
	part := aPart
]

{ #category : 'accessing' }
XLSXTable >> sheet [

	^ sheet
]

{ #category : 'testing' }
XLSXTable >> showsBlankRow [
	"Whether the file says that the table has no data. A table has one row at least, so Excel shows a blank one, which is the place of the first record."

	^ self root booleanAt: #insertRow
]

{ #category : 'signalling' }
XLSXTable >> signalBadHeaderAt: aReference because: aReason [

	XLSXEditError signal: ('{1} is a header of the table {2}: {3}.' format: {
				 aReference.
				 self name printString.
				 aReason })
]
