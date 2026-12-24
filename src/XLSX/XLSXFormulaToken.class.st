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

{ #category : 'testing' }
XLSXFormulaToken >> isReference [

	^ false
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

{ #category : 'accessing' }
XLSXFormulaToken >> text [
	^ text
]
