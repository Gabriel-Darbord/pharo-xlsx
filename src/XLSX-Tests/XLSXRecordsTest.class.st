"
I test the rows of a sheet as arrays and dictionaries.
"
Class {
	#name : 'XLSXRecordsTest',
	#superclass : 'XLSXTestCase',
	#category : 'XLSX-Tests-Tests',
	#package : 'XLSX-Tests',
	#tag : 'Tests'
}

{ #category : 'tests' }
XLSXRecordsTest >> testArraysHaveOneSize [

	| sheet |
	sheet := self newSheet.
	sheet
		at: 'B1' put: 1;
		at: 'A3' put: 2.
	self assert: sheet asArrays equals: #( #( nil 1 ) #( nil nil ) #( 2 nil ) )
]

{ #category : 'tests' }
XLSXRecordsTest >> testCellFarAwayMakesNoLargeArray [

	| sheet |
	sheet := self newSheet.
	sheet at: 'XFD1048576' put: 1.
	self should: [ sheet asArrays ] raise: XLSXValueError
]

{ #category : 'tests' }
XLSXRecordsTest >> testDictionaries [

	| sheet |
	sheet := self newSheet.
	sheet addDictionaries: {
			{
				(#name -> 'Ada').
				(#born -> 1815) } asOrderedDictionary.
			{
				(#name -> 'Alan').
				(#city -> 'London') } asOrderedDictionary }.
	self
		assert: (self rereadSheet: sheet) asArrays
		equals: #( #( 'name' 'born' 'city' ) #( 'Ada' 1815 nil ) #( 'Alan' nil 'London' ) ).
	self assert: ((self rereadSheet: sheet) asDictionaries collect: [ :each | each associations ]) equals: {
			{
				('name' -> 'Ada').
				('born' -> 1815).
				('city' -> nil) }.
			{
				('name' -> 'Alan').
				('born' -> nil).
				('city' -> 'London') } }
]

{ #category : 'tests' }
XLSXRecordsTest >> testDictionaryWithAnUnknownKey [
	"The error comes before any cell changes."

	| sheet |
	sheet := self newSheet.
	sheet addRow: #( 'a' ).
	self
		should: [
				sheet addDictionaries: {
						{ (#a -> 1) } asDictionary.
						{ (#other -> 1) } asDictionary } ]
		raise: XLSXValueError
		whoseDescriptionIncludes: 'other'
		description: 'No column has the key'.
	self assert: sheet asArrays equals: #( #( 'a' ) )
]

{ #category : 'tests' }
XLSXRecordsTest >> testEmptySheet [

	self assertEmpty: self newSheet asArrays.
	self assertEmpty: self newSheet asDictionaries.
	self assertEmpty: (self newSheet
			 addDictionaries: #(  );
			 addRows: #(  );
			 yourself) asArrays
]

{ #category : 'tests' }
XLSXRecordsTest >> testMoreDictionariesFindTheirColumns [

	| sheet |
	sheet := self newSheet.
	sheet addRow: #( 'b' 'a' ).
	sheet addDictionaries: { {
			(#a -> 1).
			(#b -> 2) } asDictionary }.
	self assert: sheet asArrays equals: #( #( 'b' 'a' ) #( 2 1 ) )
]

{ #category : 'tests' }
XLSXRecordsTest >> testTwoColumnsWithOneName [

	| sheet |
	sheet := self newSheet.
	sheet addRows: #( #( 'a' 'a' ) #( 1 2 ) ).
	self should: [ sheet asDictionaries ] raise: XLSXValueError
]

{ #category : 'tests' }
XLSXRecordsTest >> testValueWithoutAKey [

	| sheet |
	sheet := self newSheet.
	sheet addRows: #( #( 'a' nil 'c' ) #( 1 2 3 ) ).
	self
		should: [ sheet asDictionaries ]
		raise: XLSXValueError
		whoseDescriptionIncludes: 'B2'
		description: 'The value would be lost'
]
