Extension { #name : 'Date' }

{ #category : '*XLSX' }
Date >> asXLSXContentIn: aCalendar [

	^ XLSXContent number: (aCalendar numberForDate: self) format: 'yyyy-mm-dd'
]
