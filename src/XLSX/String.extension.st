Extension { #name : 'String' }

{ #category : '*XLSX' }
String >> asXLSXArea [

	^ XLSXArea
		  from: self
		  ifInvalid: [ XLSXValueError signal: ('{1} is not an area of cells, such as A1:C3.' format: { self printString }) ]
]

{ #category : '*XLSX' }
String >> asXLSXContentIn: aCalendar [

	^ XLSXContent string: self
]

{ #category : '*XLSX' }
String >> asXLSXFormula [
	"The string as a formula for a cell. The equals sign is not needed."

	"'SUM(A1:A9)' asXLSXFormula"

	^ XLSXFormula text: (XLSXFormula checkedText: self)
]

{ #category : '*XLSX' }
String >> asXLSXLinkTarget [
	"A place of the workbook as the target of a relationship, which is an address where some letters need their number."

	^ String streamContents: [ :stream |
			  self do: [ :each |
					  (each charCode <= 32 or: [ '"<>\^`{|}%#' includes: each ])
						  ifTrue: [
								  stream
									  nextPut: $%;
									  nextPutAll: (each charCode printPaddedWith: $0 to: 2 base: 16) ]
						  ifFalse: [ stream nextPut: each ] ] ]
]

{ #category : '*XLSX' }
String >> asXLSXReference [

	^ XLSXReference
		  from: self
		  ifInvalid: [ XLSXValueError signal: ('{1} is not the address of a cell, such as B2.' format: { self printString }) ]
]

{ #category : '*XLSX' }
String >> hasXLSXText: aString at: start [
	"Whether the other string is there, in upper or lower case."

	start + aString size - 1 > self size ifTrue: [ ^ false ].
	aString withIndexDo: [ :each :index | (self at: start + index - 1) asUppercase = each ifFalse: [ ^ false ] ].
	^ true
]

{ #category : '*XLSX' }
String >> isSameXLSXNameAs: aString [
	"Whether Excel takes both for one name. The case of all alphabets counts, and #sameAs: knows only the Latin one."

	"('Жук' isSameXLSXNameAs: 'жУК') >>> true"

	^ self = aString or: [ self size = aString size and: [ self asLowercase = aString asLowercase ] ]
]
