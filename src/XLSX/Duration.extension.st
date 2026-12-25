Extension { #name : 'Duration' }

{ #category : '*XLSX' }
Duration >> asXLSXContentIn: aCalendar [

	^ XLSXContent number: (self asNanoSeconds / 86400000000000) asFloat format: '[h]:mm:ss'
]
