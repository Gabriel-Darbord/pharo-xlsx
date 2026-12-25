Extension { #name : 'Integer' }

{ #category : '*XLSX' }
Integer >> asXLSXContentIn: aCalendar [

	^ XLSXContent integer: self
]
