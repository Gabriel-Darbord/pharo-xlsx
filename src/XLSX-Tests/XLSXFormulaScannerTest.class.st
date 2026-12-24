"
I test how the references of a formula are found and moved.
"
Class {
	#name : 'XLSXFormulaScannerTest',
	#superclass : 'TestCase',
	#category : 'XLSX-Tests-Reading',
	#package : 'XLSX-Tests',
	#tag : 'Reading'
}

{ #category : 'tests' }
XLSXFormulaScannerTest >> referencesOf: aString [

	^ (XLSXFormulaScanner tokensOf: aString) select: [ :each | each isReference ] thenCollect: [ :each | each text ]
]

{ #category : 'tests' }
XLSXFormulaScannerTest >> testFindsReferences [

	self assert: (self referencesOf: 'SUM(A1:$B$2,C3)+Sheet2!D4') asArray equals: #( 'A1:$B$2' 'C3' 'Sheet2!D4' ).
	self assert: (self referencesOf: 'SUM(A:C)+SUM(1:3)') asArray equals: #( 'A:C' '1:3' ).
	self assert: (self referencesOf: '''It''''s mine''!A1') asArray equals: #( '''It''''s mine''!A1' )
]

{ #category : 'tests' }
XLSXFormulaScannerTest >> testKeepsTheText [

	#( 'SUM(A1:B2)*2' ' A1 + "it''s ""A1""" ' '''My sheet''!$A$1:B2' 'Table1[[#This Row],[Price]]*2' '{1,2;3,4}' '1.5E+3-A1'
	   '#REF!+1' 'a.b_c' '[1]Sheet!A1' 'IF(A1<>"",A:A,3:3)' ) do: [ :each |
		self assert: (XLSXFormulaScanner textOf: (XLSXFormulaScanner tokensOf: each)) equals: each ]
]

{ #category : 'tests' }
XLSXFormulaScannerTest >> testLeavesWhatOnlyLooksLikeAReference [

	#( '"A1"' 'LOG10(2)' 'YEAR2020' 'A1B' 'Table1[A1]' 'XFE1' 'A1.b' 'A0' ) do: [ :each | self assertEmpty: (self referencesOf: each) ]
]

{ #category : 'tests' }
XLSXFormulaScannerTest >> testNamesTheSheetsOfAReference [

	| reference |
	reference := XLSXFormulaReference from: '''It''''s mine''!A1' ifInvalid: [ self fail ].
	self assert: reference sheetName equals: 'It''s mine'.
	self deny: reference isExternal.
	self assert: (XLSXFormulaReference from: '[1]Sheet!A1' ifInvalid: [ self fail ]) isExternal
]

{ #category : 'tests' }
XLSXFormulaScannerTest >> testTranslatesAsCopyingDoes [

	self assert: (XLSXFormulaScanner translate: 'A1+$A1+A$1+$A$1' byRows: 2 columns: 1) equals: 'B3+$A3+B$1+$A$1'.
	self assert: (XLSXFormulaScanner translate: 'SUM(A1:B2)&"A1"' byRows: 1 columns: 0) equals: 'SUM(A2:B3)&"A1"'.
	self assert: (XLSXFormulaScanner translate: 'SUM(A:A)+SUM(2:2)' byRows: 1 columns: 1) equals: 'SUM(B:B)+SUM(3:3)'
]
