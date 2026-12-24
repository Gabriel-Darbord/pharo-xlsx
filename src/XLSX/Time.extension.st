Extension { #name : 'Time' }

{ #category : '*XLSX' }
Time >> asXLSXContentIn: aCalendar [

	^ XLSXContent number: (self asNanoSeconds / 86400000000000) asFloat format: 'h:mm:ss'
]
