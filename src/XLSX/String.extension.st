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
