"
I am a word of a formula: a #string, a #number, a #name, a #function, an #error, a #table reference or an #operator. The texts of the words, put together, are the formula.
"
Class {
	#name : 'XLSXFormulaToken',
	#superclass : 'Object',
	#instVars : [
		'kind',
		'text'
	],
	#category : 'XLSX-Formulas',
	#package : 'XLSX',
	#tag : 'Formulas'
}

{ #category : 'instance creation' }
XLSXFormulaToken class >> kind: aSymbol text: aString [

	^ self new setKind: aSymbol text: aString
]

{ #category : 'visiting' }
XLSXFormulaToken >> addTargetsIn: aSheet for: dependencies to: targets [
	"Add the areas that I read. Answer false when nobody can know them, as for the cells between two calculated ends."

	kind == #name ifTrue: [ ^ dependencies addName: text in: aSheet to: targets ].
	kind == #table ifTrue: [ ^ dependencies addTable: text in: aSheet to: targets ].
	kind == #operator ifTrue: [ ^ text ~= ':' ].
	^ (self isFunctionIn: XLSXDependencies functionsThatReadAnyCell) not
]

{ #category : 'testing' }
XLSXFormulaToken >> isFunctionIn: names [
	"Whether I am one of these functions. A new function has a prefix such as _xlfn. in the file."

	^ kind == #function and: [ names includes: (text allButFirst: (text lastIndexOf: $.)) asUppercase ]
]

{ #category : 'testing' }
XLSXFormulaToken >> isReference [

	^ false
]

{ #category : 'testing' }
XLSXFormulaToken >> isUnfinished [
	"Whether the formula ends before my last quote or bracket."

	kind == #string ifTrue: [ ^ text size = 1 or: [ text last ~= $" or: [ (text occurrencesOf: $") odd ] ] ].
	kind == #table ifTrue: [ ^ text last ~= $] ].
	^ kind == #operator and: [ text first = $' ]
]

{ #category : 'testing' }
XLSXFormulaToken >> isWord [
	"Whether I name something: a name of the workbook, a function or a table."

	^ #( #name #function #table ) includes: kind
]

{ #category : 'accessing' }
XLSXFormulaToken >> kind [
	^ kind
]

{ #category : 'copying' }
XLSXFormulaToken >> movedByRows: rows columns: columns [

	^ self
]

{ #category : 'printing' }
XLSXFormulaToken >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: kind;
		space;
		print: self text;
		nextPut: $)
]

{ #category : 'initialization' }
XLSXFormulaToken >> setKind: aSymbol text: aString [

	kind := aSymbol.
	text := aString
]

{ #category : 'moving' }
XLSXFormulaToken >> shiftedBy: aShift in: aSheet [
	"The word as a formula of the sheet needs it after the change, or nil when its cells are lost."

	^ aShift word: self in: aSheet
]

{ #category : 'accessing' }
XLSXFormulaToken >> text [
	^ text
]
