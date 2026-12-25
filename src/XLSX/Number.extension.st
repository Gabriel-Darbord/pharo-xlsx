Extension { #name : 'Number' }

{ #category : '*XLSX' }
Number >> asXLSXContentIn: aCalendar [

	^ XLSXContent float: self asFloat
]
