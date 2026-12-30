"
I am a cell. My value is a number, a string, a boolean, a date, a time, a duration, an XLSXErrorValue or nil. When I have a formula, my value is its last result, which the file holds, or which the package XLSX-Computation computed. It is nil when an edit made it wrong.

	cell := sheet cellAt: 'B2'.
	cell value.
	cell formula.	""'SUM(B3:B9)', or nil""
	cell style numberFormat code	""'0.00'""
"
Class {
	#name : 'XLSXCell',
	#superclass : 'Object',
	#instVars : [
		'row',
		'column',
		'type',
		'text',
		'formula',
		'styleIndex',
		'start',
		'stop',
		'changes'
	],
	#category : 'XLSX-Model',
	#package : 'XLSX',
	#tag : 'Model'
}

{ #category : 'private' }
XLSXCell >> booleanValue [

	(#( '1' 'true' ) includes: text) ifTrue: [ ^ true ].
	(#( '0' 'false' ) includes: text) ifTrue: [ ^ false ].
	text isEmpty ifTrue: [ ^ nil ].
	^ self signalBadValue
]

{ #category : 'accessing' }
XLSXCell >> changes [
	"What the file has to say in another way: my #address, my #style, my #value with the formula, the text of my #formula, or my #result alone."

	^ changes ifNil: [ #(  ) ]
]

{ #category : 'editing' }
XLSXCell >> clear [
	"Remove the value and the formula, and keep the style."

	self value: nil
]

{ #category : 'accessing' }
XLSXCell >> column [
	^ column
]

{ #category : 'accessing' }
XLSXCell >> column: aColumn [
	"The row moves me."

	column := aColumn
]

{ #category : 'private' }
XLSXCell >> dateValue [
	"A date in text, such as 2024-01-31T12:00:00, or a time alone. It has no time zone, so the offset is zero."

	text isEmpty ifTrue: [ ^ nil ].
	^ [
		  (text includes: $-)
			  ifTrue: [ (DateAndTime fromString: text) translateTo: Duration zero ]
			  ifFalse: [ Time fromString: (text copyWithout: $Z) ] ]
		  on: Error
		  do: [ self signalBadValue ]
]

{ #category : 'editing' }
XLSXCell >> dropResult [
	"My value may be wrong after an edit. Without it, Excel computes the formula when it opens the file."

	text ifNil: [ ^ self ].
	row beChanged.
	type := #n.
	text := nil.
	self noteChange: #result.
	self workbook resultDropped: self
]

{ #category : 'testing' }
XLSXCell >> fillsCellWithoutResult [
	"The program that wrote the file may have left out the other cells of an array formula."

	| area rows |
	area := self resultArea.
	area isOneCell ifTrue: [ ^ false ].
	rows := self sheet rowsIn: area.
	^ rows size < area numberOfRows or: [
		  rows anySatisfy: [ :each | (each hasResultsFrom: area firstColumn to: area lastColumn) not ] ]
]

{ #category : 'private' }
XLSXCell >> forgetFormula [
	"The cells that share my formula get it from another cell."

	formula ifNil: [ ^ self ].
	formula isMaster ifTrue: [ self sheet passOnFormulaOf: self ].
	formula := nil.
	self workbook formulaRemoved
]

{ #category : 'accessing' }
XLSXCell >> formula [
	"The text of my formula without the equals sign, or nil when I have none."

	^ formula ifNotNil: [ formula textAt: self reference ]
]

{ #category : 'editing' }
XLSXCell >> formula: aString [
	"See XLSXSheet>>at:putFormula:. A cell without a formula has nil."

	aString ifNil: [ ^ self value: nil ].
	row beChanged.
	self sheet at: self reference putFormula: aString
]

{ #category : 'accessing' }
XLSXCell >> formulaObject [

	^ formula
]

{ #category : 'initialization' }
XLSXCell >> formulaObject: aFormula [

	formula := aFormula
]

{ #category : 'testing' }
XLSXCell >> hasDynamicArray [
	"Whether I have an array formula of Excel 365, which fills as many cells as its array needs. The file says so with a word that I do not keep, so I look at the file again."

	| offset |
	(formula isNotNil and: [ formula isArray and: [ self isNew not ] ]) ifFalse: [ ^ false ].
	offset := row start.
	^ ((XLSXDocument
		    on: (self sheet source copyFrom: offset + start + 1 to: offset + stop)
		    limits: self workbook package limits
		    source: self sheet part name) root attributeAt: #cm) isNotNil
]

{ #category : 'testing' }
XLSXCell >> hasFormula [

	^ formula isNotNil
]

{ #category : 'testing' }
XLSXCell >> hasResult [
	"Whether I have a value. An empty text is one, but a file may have an empty element in the place of a number."

	^ text isNotNil and: [ text isNotEmpty or: [ type == #str ] ]
]

{ #category : 'testing' }
XLSXCell >> isEmpty [
	"Whether I have no value and no formula, but maybe a style."

	^ text isNil and: [ formula isNil ]
]

{ #category : 'testing' }
XLSXCell >> isInSheet [
	"Whether nobody removed me from my workbook, alone or with my row or my sheet."

	^ (self workbook sheets includes: self sheet) and: [ row isInSheet and: [ (row cellAt: column) == self ] ]
]

{ #category : 'testing' }
XLSXCell >> isNew [

	^ start isNil
]

{ #category : 'testing' }
XLSXCell >> isResult [
	"Whether a formula gives my value, which may be the array formula of another cell."

	^ formula isNotNil or: [ (row sheet arrayAreaAtRow: row number column: column) isNotNil ]
]

{ #category : 'testing' }
XLSXCell >> needsResult [
	"Whether I have a formula, and I or another cell that it fills has no value."

	^ formula isNotNil and: [ self hasResult not or: [ self fillsCellWithoutResult ] ]
]

{ #category : 'private' }
XLSXCell >> noteChange: aSymbol [

	(self changes includes: aSymbol) ifFalse: [ changes := self changes , { aSymbol } ]
]

{ #category : 'accessing' }
XLSXCell >> number [
	"The number as it is in the file, even when my format shows it as a date. Answer nil when I hold no number."

	^ (type == #n and: [ text isNotNil ]) ifTrue: [ XLSXNumberParser numberFrom: text ]
]

{ #category : 'private' }
XLSXCell >> numericValue [

	| number format |
	text isEmpty ifTrue: [ ^ nil ].
	number := (XLSXNumberParser numberFrom: text) ifNil: [ ^ self signalBadValue ].
	format := self style numberFormat.
	format isDuration ifTrue: [ ^ self workbook calendar durationAt: number ].
	^ format isDate
		  ifTrue: [ self workbook calendar dateAt: number ]
		  ifFalse: [ number ]
]

{ #category : 'printing' }
XLSXCell >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: self reference;
		nextPut: $)
]

{ #category : 'accessing' }
XLSXCell >> reference [

	^ XLSXReference row: row number column: column
]

{ #category : 'accessing' }
XLSXCell >> resultArea [
	"The cells that my formula fills: mine alone, unless it is an array formula or a data table. The area of a wrong file may begin at another cell. Its values are not mine then."

	| own |
	own := self reference asXLSXArea.
	^ (formula coversOtherCells and: [ formula area first = own first ])
		  ifTrue: [ formula area ]
		  ifFalse: [ own ]
]

{ #category : 'accessing' }
XLSXCell >> row [
	^ row
]

{ #category : 'initialization' }
XLSXCell >> setRow: aRow column: aColumn [

	row := aRow.
	column := aColumn.
	type := #n.
	styleIndex := 0
]

{ #category : 'private' }
XLSXCell >> setType: aSymbol text: aString [

	type := aSymbol.
	text := aString.
	self noteChange: #value.
	self workbook valueChangedAt: self
]

{ #category : 'private' }
XLSXCell >> sharedValue [

	| index |
	text isEmpty ifTrue: [ ^ nil ].
	index := XLSXNumberParser numberFrom: text.
	(index isInteger and: [ index >= 0 ]) ifFalse: [ ^ self signalBadValue ].
	^ self workbook sharedStrings at: index
]

{ #category : 'accessing' }
XLSXCell >> sheet [

	^ row sheet
]

{ #category : 'signalling' }
XLSXCell >> signalBadValue [

	^ XLSXFormatError signal: ('The cell {1} of the sheet {2} has the value {3}, which is not possible for its type {4}.' format: {
				   self reference.
				   self sheet name printString.
				   (text truncateWithElipsisTo: 40) printString.
				   type })
]

{ #category : 'accessing' }
XLSXCell >> start [
	^ start
]

{ #category : 'initialization' }
XLSXCell >> start: anOffset [

	start := anOffset
]

{ #category : 'accessing' }
XLSXCell >> stop [
	^ stop
]

{ #category : 'initialization' }
XLSXCell >> stop: anOffset [

	stop := anOffset
]

{ #category : 'accessing' }
XLSXCell >> style [

	^ self workbook styles at: styleIndex
]

{ #category : 'editing' }
XLSXCell >> style: aStyle [
	"Take a style of my workbook, such as the one of another cell."

	row beChanged.
	styleIndex := self workbook styles indexOf: aStyle.
	self noteChange: #style
]

{ #category : 'accessing' }
XLSXCell >> styleIndex [
	^ styleIndex
]

{ #category : 'private' }
XLSXCell >> takeContent: aContent [
	"My style is kept, except when a date needs the format of a date."

	row beChanged.
	self forgetFormula.
	self setType: aContent type text: aContent text.
	(aContent isShownBy: self style numberFormat) ifFalse: [ self style: (self style withNumberFormat: aContent numberFormat code) ]
]

{ #category : 'editing' }
XLSXCell >> takeFormula: aFormula [
	"Have the same formula in another form. The result does not change."

	row beChanged.
	formula := aFormula.
	self noteChange: #formula
]

{ #category : 'private' }
XLSXCell >> takeFormulaText: aString [

	row beChanged.
	self forgetFormula.
	self setType: #n text: nil.
	formula := XLSXFormula text: aString.
	row hasFormulas: true.
	self workbook formulaAdded: self
]

{ #category : 'editing' }
XLSXCell >> takeResult: aContent [
	"What my formula gives, or the array formula that fills me. All the rest that the file says of me stays."

	row beChanged.
	type := aContent type.
	text := aContent text.
	self noteChange: #result
]

{ #category : 'accessing' }
XLSXCell >> text [
	^ text
]

{ #category : 'initialization' }
XLSXCell >> text: aString [

	text := aString
]

{ #category : 'accessing' }
XLSXCell >> type [
	^ type
]

{ #category : 'initialization' }
XLSXCell >> type: aSymbol style: anInteger [

	type := aSymbol.
	styleIndex := anInteger
]

{ #category : 'accessing' }
XLSXCell >> value [
	"What I hold, or the last result of my formula. A number with the format of a date is a date. The answer is nil after an edit that may change the result."

	self isResult ifTrue: [ self workbook updateResults ].
	text ifNil: [ ^ nil ].
	type == #n ifTrue: [ ^ self numericValue ].
	type == #s ifTrue: [ ^ self sharedValue ].
	(type == #inlineStr or: [ type == #str ]) ifTrue: [ ^ XLSXEscapes decode: text ].
	type == #b ifTrue: [ ^ self booleanValue ].
	type == #e ifTrue: [ ^ XLSXErrorValue code: text ].
	type == #d ifTrue: [ ^ self dateValue ].
	^ self signalBadValue
]

{ #category : 'editing' }
XLSXCell >> value: anObject [
	"See XLSXSheet>>at:put:."

	row beChanged.
	self sheet at: self reference put: anObject
]

{ #category : 'accessing' }
XLSXCell >> workbook [

	^ row sheet workbook
]
