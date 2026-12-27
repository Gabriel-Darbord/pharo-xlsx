"
I am a reference to cells inside a formula, such as B2, $A$1:B9, A:C or Sheet2!B2.

	reference := (XLSXFormulaScanner tokensOf: 'Sheet2!B$2') first.
	reference sheetName.	""'Sheet2'""
	(reference movedByRows: 1 columns: 1) text	""'Sheet2!C$2'""
"
Class {
	#name : 'XLSXFormulaReference',
	#superclass : 'XLSXFormulaToken',
	#instVars : [
		'first',
		'last'
	],
	#category : 'XLSX-Formulas',
	#package : 'XLSX',
	#tag : 'Formulas'
}

{ #category : 'instance creation' }
XLSXFormulaReference class >> from: aString ifInvalid: aBlock [
	"From one reference and nothing else, such as Sheet1!$A$1:$B$2."

	| tokens |
	tokens := XLSXFormulaScanner tokensOf: aString.
	^ (tokens size = 1 and: [ tokens first isReference ])
		  ifTrue: [ tokens first ]
		  ifFalse: [ aBlock value ]
]

{ #category : 'names of sheets' }
XLSXFormulaReference class >> isRowAndColumn: aString [
	"Whether the string is an address in the other notation of Excel, such as R1C1, RC or R5."

	| rest |
	rest := aString asLowercase reject: [ :each | each isDigit ].
	^ (#( 'r' 'c' 'rc' ) includes: rest) and: [ aString first isLetter ]
]

{ #category : 'names of sheets' }
XLSXFormulaReference class >> namesThisWorkbook: aPrefix [
	"Excel writes [0] for the workbook itself."

	^ (aPrefix beginsWith: '[0]') or: [ aPrefix beginsWith: '''[0]' ]
]

{ #category : 'names of sheets' }
XLSXFormulaReference class >> needsQuotes: aSheetName [
	"Quotes are never wrong. Without them, a name such as A1, R1C1 or TRUE would mean something else."

	| isPlain |
	isPlain := aSheetName allSatisfy: [ :each |
		           (XLSXFormulaCorner isLetter: each) or: [ (each between: $0 and: $9) or: [ each = $_ ] ] ].
	^ (isPlain and: [ aSheetName isNotEmpty and: [ (aSheetName first between: $0 and: $9) not ] ]) not or: [
			  (XLSXFormulaCorner cellFrom: aSheetName) isNotNil or: [
				  (self isRowAndColumn: aSheetName) or: [ #( 'true' 'false' ) includes: aSheetName asLowercase ] ] ]
]

{ #category : 'instance creation' }
XLSXFormulaReference class >> prefix: aString first: aCorner last: anotherCorner text: aText [
	"The second corner is nil for one cell."

	^ self new
		  setPrefix: aString
		  first: aCorner
		  last: anotherCorner
		  text: aText
]

{ #category : 'names of sheets' }
XLSXFormulaReference class >> prefixFor: names like: aPrefix [
	"What a formula writes before a cell of these sheets. The other prefix says whether the workbook is named too."

	| start text |
	start := (self namesThisWorkbook: aPrefix)
		         ifTrue: [ '[0]' ]
		         ifFalse: [ '' ].
	text := start , (':' join: names).
	^ (names anySatisfy: [ :each | self needsQuotes: each ])
		  ifTrue: [ '''{1}''!' format: { (text copyReplaceAll: '''' with: '''''') } ]
		  ifFalse: [ text , '!' ]
]

{ #category : 'names of sheets' }
XLSXFormulaReference class >> sheetNamesIn: aPrefix [
	"The prefix ends with an exclamation mark, as in 'My sheet'!"

	| names |
	names := aPrefix allButLast.
	(names isNotEmpty and: [ names first = $' ]) ifTrue: [ names := names allButFirst allButLast copyReplaceAll: '''''' with: '''' ].
	(self namesThisWorkbook: aPrefix) ifTrue: [ names := names allButFirst: 3 ].
	^ $: split: names
]

{ #category : 'visiting' }
XLSXFormulaReference >> addTargetsTo: targets [

	^ targets addReference: self
]

{ #category : 'accessing' }
XLSXFormulaReference >> area [

	| corners rows columns |
	corners := {
		           first.
		           (last ifNil: [ first ]) }.
	rows := corners collect: [ :each | each row ].
	columns := corners collect: [ :each | each column ].
	rows first ifNil: [
			rows := {
				        1.
				        XLSXReference maximumRow } ].
	columns first ifNil: [
			columns := {
				           1.
				           XLSXReference maximumColumn } ].
	^ XLSXArea
		  firstRow: rows first
		  column: columns first
		  lastRow: rows second
		  column: columns second
]

{ #category : 'accessing' }
XLSXFormulaReference >> corners [
	"My two ends, which are the same for one cell."

	^ {
		  first.
		  (last ifNil: [ first ]) }
]

{ #category : 'accessing' }
XLSXFormulaReference >> first [
	^ first
]

{ #category : 'testing' }
XLSXFormulaReference >> isReference [

	^ true
]

{ #category : 'testing' }
XLSXFormulaReference >> isRelative [

	^ self corners anySatisfy: [ :each | each isRelative ]
]

{ #category : 'accessing' }
XLSXFormulaReference >> last [
	^ last
]

{ #category : 'copying' }
XLSXFormulaReference >> movedByRows: rows columns: columns [
	"As copying a formula by so many rows and columns does. The corners without a dollar sign move."

	^ self withFirst: (first movedByRows: rows columns: columns) last: (last ifNotNil: [ last movedByRows: rows columns: columns ])
]

{ #category : 'initialization' }
XLSXFormulaReference >> setPrefix: aString first: aCorner last: anotherCorner text: aText [

	kind := #reference.
	prefix := aString.
	first := aCorner.
	last := anotherCorner.
	text := aText
]

{ #category : 'accessing' }
XLSXFormulaReference >> sheetName [

	^ self sheetNames ifEmpty: [ nil ] ifNotEmpty: [ :names | names first ]
]

{ #category : 'moving' }
XLSXFormulaReference >> shiftedBy: aShift in: aSheet [

	^ aShift reference: self in: aSheet
]

{ #category : 'copying' }
XLSXFormulaReference >> withFirst: aCorner last: anotherCorner [

	^ self class
		  prefix: prefix
		  first: aCorner
		  last: anotherCorner
		  text: (String streamContents: [ :stream |
					   prefix ifNotNil: [ stream nextPutAll: prefix ].
					   stream nextPutAll: aCorner asString.
					   anotherCorner ifNotNil: [
							   stream
								   nextPut: $:;
								   nextPutAll: anotherCorner asString ] ])
]
