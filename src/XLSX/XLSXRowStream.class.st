"
I write the rows of a sheet one after the other, without keeping them. See XLSXSheet>>#writeRowsWith:.

	sheet writeRowsWith: [ :rows |
		rows nextPut: #( 'Name' 'Price' ).
		1 to: 500000 do: [ :each | rows nextPut: { each printString. each / 100 } ] ]
"
Class {
	#name : 'XLSXRowStream',
	#superclass : 'Object',
	#instVars : [
		'sheet',
		'writer',
		'number',
		'styles',
		'styleIndexes',
		'columnNames',
		'hasFormulas'
	],
	#category : 'XLSX-Writing',
	#package : 'XLSX',
	#tag : 'Writing'
}

{ #category : 'private' }
XLSXRowStream >> indexOf: aStyle for: aContent [

	| known style |
	known := sheet workbook styles.
	style := aStyle ifNil: [ known at: 0 ].
	(aContent isShownBy: style numberFormat) ifFalse: [ style := style withNumberFormat: aContent numberFormat code ].
	^ known indexOf: style
]

{ #category : 'initialization' }
XLSXRowStream >> initialize [

	super initialize.
	number := 0.
	hasFormulas := false.
	styles := #(  ).
	styleIndexes := Dictionary new.
	columnNames := OrderedCollection new
]

{ #category : 'private' }
XLSXRowStream >> moveTo: aRow [

	(aRow between: number and: XLSXReference maximumRow) ifFalse: [
			XLSXValueError signal: ('The sheet {1} cannot have a row {2} after the row {3}.' format: {
						 sheet name printString.
						 aRow.
						 number }) ].
	number := aRow
]

{ #category : 'private' }
XLSXRowStream >> nameOfColumn: anInteger [

	[ columnNames size < anInteger ] whileTrue: [ columnNames add: (XLSXReference nameOfColumn: columnNames size + 1) ].
	^ columnNames at: anInteger
]

{ #category : 'writing' }
XLSXRowStream >> nextPut: values [
	"Write a row with these values from the column A. They are the ones that XLSXSheet>>#at:put: takes, and nil leaves a cell empty."

	| row |
	values size > XLSXReference maximumColumn ifTrue: [
		XLSXValueError signal: ('A row has at most {1} cells.' format: { XLSXReference maximumColumn }) ].
	self moveTo: number + 1.
	row := number printString.
	writer writeStartOfRow: number.
	values withIndexDo: [ :each :column | self put: each at: column address: (self nameOfColumn: column) , row ].
	writer writeEndOfRow
]

{ #category : 'writing' }
XLSXRowStream >> nextPutAll: rows [

	rows do: [ :each | self nextPut: each ]
]

{ #category : 'private' }
XLSXRowStream >> noteFormula [
	"The workbook has to ask for a calculation, since the formulas have no results."

	hasFormulas ifTrue: [ ^ self ].
	hasFormulas := true.
	sheet workbook
		needsCalculation: true;
		askForCalculation
]

{ #category : 'accessing' }
XLSXRowStream >> number [
	"The number of the last row, or 0 before the first one."

	^ number
]

{ #category : 'private' }
XLSXRowStream >> put: anObject at: aColumn address: aString [

	| content style |
	content := anObject asXLSXContentIn: sheet workbook calendar.
	style := self styleOf: content at: aColumn.
	(content isEmpty and: [ style = 0 ]) ifTrue: [ ^ self ].
	content hasFormula ifTrue: [ self noteFormula ].
	writer writeCellAt: aString style: style content: content
]

{ #category : 'initialization' }
XLSXRowStream >> setSheet: aSheet writer: aSheetWriter [

	sheet := aSheet.
	writer := aSheetWriter
]

{ #category : 'writing' }
XLSXRowStream >> skip: anInteger [
	"Leave empty rows."

	self moveTo: number + anInteger
]

{ #category : 'private' }
XLSXRowStream >> styleOf: aContent at: aColumn [
	"The index of the style. A date in a column without a format of dates gets one, as in a cell that is there."

	| style |
	style := styles at: aColumn ifAbsent: [ nil ].
	(style isNil and: [ aContent numberFormat isNil ]) ifTrue: [ ^ 0 ].
	^ styleIndexes
		  at: {
				  style.
				  (aContent numberFormat ifNotNil: [ :format | format code ]) }
		  ifAbsentPut: [ self indexOf: style for: aContent ]
]

{ #category : 'accessing' }
XLSXRowStream >> styles: aCollection [
	"The styles of the columns from A, for the rows that follow. A nil gives the usual style."

	styles := aCollection asArray
]
