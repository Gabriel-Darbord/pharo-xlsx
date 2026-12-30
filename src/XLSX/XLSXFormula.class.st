"
I am the formula of a cell. Several cells may share one formula: then I translate the text of the first cell to the place of mine, as copying the cell would.

	(sheet cellAt: 'B3') formula.	""'B1+B2'""
	(sheet cellAt: 'B3') formulaObject isShared
"
Class {
	#name : 'XLSXFormula',
	#superclass : 'Object',
	#instVars : [
		'text',
		'kind',
		'area',
		'sharedIndex',
		'master',
		'masterCell',
		'tokens',
		'extent'
	],
	#category : 'XLSX-Formulas',
	#package : 'XLSX',
	#tag : 'Formulas'
}

{ #category : 'checking' }
XLSXFormula class >> checkWordsOf: aString [

	| closing |
	closing := OrderedCollection new.
	(XLSXFormulaScanner tokensOf: aString) do: [ :each |
			each isUnfinished ifTrue: [ self signalBadFormula: aString because: 'a quote or a bracket is not closed' ].
			each text = '(' ifTrue: [ closing addLast: ')' ].
			each text = '{' ifTrue: [ closing addLast: '}' ].
			((each text = ')' or: [ each text = '}' ]) and: [ closing isEmpty or: [ closing removeLast ~= each text ] ]) ifTrue: [
				self signalBadFormula: aString because: 'a parenthesis is closed but not opened' ].
			(each text = ';' and: [ closing isEmpty or: [ closing last ~= '}' ] ]) ifTrue: [
				self signalBadFormula: aString because: 'the arguments need commas between them, not semicolons' ] ].
	closing ifNotEmpty: [ self signalBadFormula: aString because: 'a parenthesis is not closed' ]
]

{ #category : 'checking' }
XLSXFormula class >> checkedText: aString [
	"The text for the file, without the equals sign. I know the words of a formula and not its grammar, so I refuse only the errors that make Excel repair the file most often."

	| text |
	text := aString trimBoth.
	(text beginsWith: '=') ifTrue: [ text := text allButFirst trimBoth ].
	text ifEmpty: [ XLSXValueError signal: 'A formula cannot be empty.' ].
	text size > self maximumSize ifTrue: [
			XLSXValueError signal: ('A formula has at most {1} characters. This one has {2}.' format: {
						 self maximumSize.
						 text size }) ].
	self checkWordsOf: text.
	^ text
]

{ #category : 'accessing' }
XLSXFormula class >> maximumSize [
	"The longest formula that Excel opens."

	^ 8192
]

{ #category : 'signalling' }
XLSXFormula class >> signalBadFormula: aString because: aReason [

	XLSXValueError signal: ('The formula {1} is not possible: {2}.' format: {
				 (aString truncateWithElipsisTo: 80) printString.
				 aReason })
]

{ #category : 'instance creation' }
XLSXFormula class >> text: aString [
	"A formula of one cell, without the equals sign."

	^ self new
		  setKind: #normal
		  text: aString
		  area: nil
		  sharedIndex: nil
]

{ #category : 'accessing' }
XLSXFormula >> addFollowerAt: aReference [
	"Remember which cells share me. The area in the file may be too small."

	extent := (extent ifNil: [ XLSXArea from: masterCell ]) including: aReference
]

{ #category : 'accessing' }
XLSXFormula >> area [
	^ area
]

{ #category : 'converting' }
XLSXFormula >> asXLSXContentIn: aCalendar [

	^ XLSXContent formula: text
]

{ #category : 'testing' }
XLSXFormula >> beginsAt: aReference [
	"Whether the first cell of my results is the one with the formula. It is another one in a wrong file only."

	^ area isNil or: [ area first = aReference asXLSXArea first ]
]

{ #category : 'private' }
XLSXFormula >> checkMasterAt: aReference [

	master ifNil: [
			XLSXFormatError signal: ('The cell {1} shares the formula {2}, which no cell gives.' format: {
						 aReference.
						 sharedIndex }) ]
]

{ #category : 'testing' }
XLSXFormula >> coversOtherCells [
	"Whether my results fill several cells, which only have a meaning together."

	^ (self isArray or: [ self isDataTable ]) and: [ area isNotNil and: [ area isOneCell not ] ]
]

{ #category : 'accessing' }
XLSXFormula >> extent [
	"An area with all the cells that share me."

	^ extent ifNil: [ XLSXArea from: masterCell ]
]

{ #category : 'testing' }
XLSXFormula >> isArray [

	^ kind == #array
]

{ #category : 'testing' }
XLSXFormula >> isDataTable [

	^ kind == #dataTable
]

{ #category : 'testing' }
XLSXFormula >> isMaster [
	"Whether other cells may share my text."

	^ self isShared and: [ text isNotEmpty ]
]

{ #category : 'testing' }
XLSXFormula >> isShared [

	^ kind == #shared
]

{ #category : 'accessing' }
XLSXFormula >> kind [
	^ kind
]

{ #category : 'accessing' }
XLSXFormula >> master [

	^ master
]

{ #category : 'accessing' }
XLSXFormula >> masterCell [

	^ masterCell
]

{ #category : 'initialization' }
XLSXFormula >> setCell: aReference [
	"The place that my text is written for."

	masterCell := aReference
]

{ #category : 'initialization' }
XLSXFormula >> setExtent: anArea [

	extent := anArea
]

{ #category : 'initialization' }
XLSXFormula >> setKind: aSymbol text: aString area: anArea sharedIndex: anInteger [

	kind := aSymbol.
	text := aString.
	area := anArea.
	sharedIndex := anInteger
]

{ #category : 'initialization' }
XLSXFormula >> setMaster: aFormula [

	master := aFormula
]

{ #category : 'accessing' }
XLSXFormula >> sharedIndex [
	^ sharedIndex
]

{ #category : 'accessing' }
XLSXFormula >> text [
	"The text in the file, which is empty when I share the formula of another cell."

	^ text
]

{ #category : 'accessing' }
XLSXFormula >> textAt: aReference [
	"The text for the cell at this place, without the equals sign. A data table has none."

	text isNotEmpty ifTrue: [ ^ text ].
	kind == #dataTable ifTrue: [ ^ nil ].
	^ XLSXFormulaScanner textOf: (self tokensAt: aReference)
]

{ #category : 'accessing' }
XLSXFormula >> tokensAt: aReference [
	"The words of my formula for the cell at this place. The words of a formula that cells share are kept for them."

	| rows columns |
	text isNotEmpty ifTrue: [
			self isShared ifFalse: [ ^ XLSXFormulaScanner tokensOf: text ].
			^ tokens ifNil: [ tokens := XLSXFormulaScanner tokensOf: text ] ].
	self isShared ifFalse: [ ^ #(  ) ].
	self checkMasterAt: aReference.
	rows := aReference row - master masterCell row.
	columns := aReference column - master masterCell column.
	^ (master tokensAt: master masterCell) collect: [ :each | each movedByRows: rows columns: columns ]
]

{ #category : 'copying' }
XLSXFormula >> withText: aString area: anArea [
	"The same kind of formula with another text, at another place."

	^ self class new
		  setKind: kind
		  text: aString
		  area: anArea
		  sharedIndex: sharedIndex
]
