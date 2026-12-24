Extension { #name : 'Boolean' }

{ #category : '*XLSX' }
Boolean >> asXLSXContentIn: aCalendar [

	^ XLSXContent type: #b text: (self
			   ifTrue: [ '1' ]
			   ifFalse: [ '0' ])
]
