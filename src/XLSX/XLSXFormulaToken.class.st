"
I am a word of a formula: a #string, a #number, a #name, a #function, an #error, a #table reference or an #operator. The texts of the words, put together, are the formula.
"
Class {
	#name : 'XLSXFormulaToken',
	#superclass : 'Object',
	#instVars : [
		'kind',
		'text',
		'prefix'
	],
	#category : 'XLSX-Formulas',
	#package : 'XLSX',
	#tag : 'Formulas'
}

{ #category : 'instance creation' }
XLSXFormulaToken class >> kind: aSymbol text: aString prefix: aPrefix [
	"The prefix is the start of the text that names a sheet, or nil."

	^ self new setKind: aSymbol text: aString prefix: aPrefix
]

{ #category : 'visiting' }
XLSXFormulaToken >> addTargetsTo: targets [
	"Add the areas that I read. Answer false when nobody can know them, as for the cells between two calculated ends."

	kind == #name ifTrue: [ ^ targets addName: self ].
	kind == #table ifTrue: [ ^ targets addTable: text ].
	kind == #function ifTrue: [ ^ targets addFunction: self ].
	^ kind ~~ #operator or: [ text ~= ':' ]
]

{ #category : 'testing' }
XLSXFormulaToken >> isExternal [
	"Whether I am of another workbook, as [1]Sheet1!A1 is. The number 0 means this one."

	^ prefix isNotNil and: [ (prefix includes: $[) and: [ (XLSXFormulaReference namesThisWorkbook: prefix) not ] ]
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
XLSXFormulaToken >> isRelative [
	"Whether I mean another cell when the formula is copied to another place."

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
XLSXFormulaToken >> isVariable [
	"Whether I am a variable of LET or LAMBDA."

	^ kind == #name and: [ text beginsWith: '_xlpm.' ]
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

{ #category : 'accessing' }
XLSXFormulaToken >> prefix [
	"What names the sheet, up to the exclamation mark, or nil."

	^ prefix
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
XLSXFormulaToken >> setKind: aSymbol text: aString prefix: aPrefix [

	kind := aSymbol.
	text := aString.
	prefix := aPrefix
]

{ #category : 'initialization' }
XLSXFormulaToken >> setPrefix: aPrefix text: aString [

	prefix := aPrefix.
	text := aString
]

{ #category : 'accessing' }
XLSXFormulaToken >> sheetNames [
	"The names before the exclamation mark: none, one, or the two ends of Sheet1:Sheet3!A1."

	^ prefix ifNil: [ #(  ) ] ifNotNil: [ XLSXFormulaReference sheetNamesIn: prefix ]
]

{ #category : 'moving' }
XLSXFormulaToken >> shiftedBy: aShift in: aSheet [
	"The word as a formula of the sheet needs it after the change, or nil when its cells are lost."

	^ aShift word: self in: aSheet
]

{ #category : 'accessing' }
XLSXFormulaToken >> tableHeaders [
	"The headers of the columns that I name, in lower case. In Sales[[#Totals],[Price]:[Tax]] they are price and tax. An apostrophe comes before a letter that would mean something else."

	| headers name isEscaped |
	kind == #table ifFalse: [ ^ #(  ) ].
	headers := OrderedCollection new.
	name := WriteStream on: String new.
	isEscaped := false.
	(text allButFirst: (text indexOf: $[) - 1) do: [ :each |
			isEscaped not & (each = $')
				ifTrue: [ isEscaped := true ]
				ifFalse: [
						isEscaped not & ('[]' includes: each)
							ifTrue: [
									each = $] ifTrue: [ headers add: name contents asLowercase ].
									name reset ]
							ifFalse: [ (isEscaped not and: [ name position = 0 and: [ each = $@ ] ]) ifFalse: [ name nextPut: each ] ].
						isEscaped := false ] ].
	^ headers reject: [ :each | each isAllSeparators or: [ #( '#all' '#data' '#headers' '#totals' '#this row' ) includes: each ] ]
]

{ #category : 'accessing' }
XLSXFormulaToken >> tableName [
	"The table that I name, in lower case. It is empty in a formula of the table itself, such as [@Price]."

	^ ((prefix ifNil: [ text ] ifNotNil: [ text allButFirst: prefix size ]) copyUpTo: $[) asLowercase
]

{ #category : 'accessing' }
XLSXFormulaToken >> text [
	^ text
]

{ #category : 'converting' }
XLSXFormulaToken >> withSheetNames: names [
	"The same word of other sheets."

	| newPrefix |
	newPrefix := XLSXFormulaReference prefixFor: names like: prefix.
	^ self copy
		  setPrefix: newPrefix text: newPrefix , (text allButFirst: prefix size);
		  yourself
]
