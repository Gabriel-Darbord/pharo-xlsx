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
		'prefix',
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

{ #category : 'instance creation' }
XLSXFormulaReference class >> prefix: aString first: aCorner last: anotherCorner text: aText [
	"The second corner is nil for one cell."

	^ self new
		  setPrefix: aString
		  first: aCorner
		  last: anotherCorner
		  text: aText
]

{ #category : 'accessing' }
XLSXFormulaReference class >> sheetNamesIn: aPrefix [
	"The prefix ends with an exclamation mark, as in 'My sheet'!"

	| names |
	names := aPrefix allButLast.
	(names isNotEmpty and: [ names first = $' ]) ifTrue: [ names := names allButFirst allButLast copyReplaceAll: '''''' with: '''' ].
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
XLSXFormulaReference >> hasRelativeRow [
	"Whether copying the formula to another row changes me."

	^ self corners anySatisfy: [ :each | each row isNotNil and: [ each rowIsFixed not ] ]
]

{ #category : 'testing' }
XLSXFormulaReference >> isExternal [
	"Whether the reference is to another workbook, such as [1]Sheet1!A1."

	^ prefix isNotNil and: [ prefix includes: $[ ]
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

{ #category : 'accessing' }
XLSXFormulaReference >> prefix [
	^ prefix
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

{ #category : 'accessing' }
XLSXFormulaReference >> sheetNames [
	"The names before the exclamation mark: none, one, or the two ends of Sheet1:Sheet3!A1."

	^ prefix ifNil: [ #(  ) ] ifNotNil: [ self class sheetNamesIn: prefix ]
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
