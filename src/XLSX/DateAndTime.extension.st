Extension { #name : 'DateAndTime' }

{ #category : '*XLSX' }
DateAndTime >> asXLSXContentIn: aCalendar [
	"The cell shows the date and the time that I show. A workbook has no time zones."

	^ XLSXContent number: (aCalendar numberForDateAndTime: self) format: 'yyyy-mm-dd h:mm:ss'
]
