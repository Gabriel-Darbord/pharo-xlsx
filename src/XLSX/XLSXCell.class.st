"
I am a cell. My value is a number, a string, a boolean, a date, a time, a duration, an XLSXErrorValue or nil. When I have a formula, my value is its last result, which the file holds. This library does not compute formulas.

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
		'stop'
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
XLSXCell >> column [
	^ column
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

{ #category : 'accessing' }
XLSXCell >> formula [
	"The text of my formula without the equals sign, or nil when I have none."

	^ formula ifNotNil: [ formula textAt: self reference ]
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
XLSXCell >> hasFormula [

	^ formula isNotNil
]

{ #category : 'testing' }
XLSXCell >> isEmpty [
	"Whether I have no value and no formula, but maybe a style."

	^ text isNil and: [ formula isNil ]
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

{ #category : 'accessing' }
XLSXCell >> styleIndex [
	^ styleIndex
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
	"What I hold, or the last result of my formula. A number with the format of a date is a date."

	text ifNil: [ ^ nil ].
	type == #n ifTrue: [ ^ self numericValue ].
	type == #s ifTrue: [ ^ self sharedValue ].
	(type == #inlineStr or: [ type == #str ]) ifTrue: [ ^ XLSXEscapes decode: text ].
	type == #b ifTrue: [ ^ self booleanValue ].
	type == #e ifTrue: [ ^ XLSXErrorValue code: text ].
	type == #d ifTrue: [ ^ self dateValue ].
	^ self signalBadValue
]

{ #category : 'accessing' }
XLSXCell >> workbook [

	^ row sheet workbook
]
