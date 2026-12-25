"
I test the two calendars of Excel.
"
Class {
	#name : 'XLSXCalendarTest',
	#superclass : 'TestCase',
	#category : 'XLSX-Tests-Reading',
	#package : 'XLSX-Tests',
	#tag : 'Reading'
}

{ #category : 'tests' }
XLSXCalendarTest >> dayAt: aNumber in: aCalendar [

	| date |
	date := aCalendar dateAt: aNumber.
	^ {
		  date year.
		  date month.
		  date dayOfMonth }
]

{ #category : 'tests' }
XLSXCalendarTest >> testAnswersATimeWithoutADay [

	self assert: (XLSXCalendar new dateAt: 0.75) equals: (Time hour: 18 minute: 0 second: 0)
]

{ #category : 'tests' }
XLSXCalendarTest >> testCountsFrom1900 [
	"Excel believes that 1900 had a 29 February: the day 60 is no date."

	| calendar |
	calendar := XLSXCalendar new.
	self assert: (self dayAt: 1 in: calendar) equals: #( 1900 1 1 ).
	self assert: (self dayAt: 59 in: calendar) equals: #( 1900 2 28 ).
	self assert: (calendar dateAt: 60) equals: 60.
	self assert: (self dayAt: 61 in: calendar) equals: #( 1900 3 1 ).
	self assert: (self dayAt: 45292 in: calendar) equals: #( 2024 1 1 ).
	self assert: (self dayAt: 2958465 in: calendar) equals: #( 9999 12 31 )
]

{ #category : 'tests' }
XLSXCalendarTest >> testCountsFrom1904 [

	| calendar |
	calendar := XLSXCalendar new startsIn1904: true.
	self assert: (self dayAt: 1 in: calendar) equals: #( 1904 1 2 ).
	self assert: (self dayAt: 60 in: calendar) equals: #( 1904 3 1 ).
	self assert: (self dayAt: 43830 in: calendar) equals: #( 2024 1 1 )
]

{ #category : 'tests' }
XLSXCalendarTest >> testLeavesNumbersThatAreNoDates [

	#( -1 2958466 1.0e300 ) do: [ :each | self assert: (XLSXCalendar new dateAt: each) equals: each ]
]

{ #category : 'tests' }
XLSXCalendarTest >> testNumbersEveryDateBack [

	self assert: (XLSXCalendar new numberForDate: (Date year: 1900 month: 3 day: 1)) equals: 61.
	{
		XLSXCalendar new.
		(XLSXCalendar new startsIn1904: true) } do: [ :calendar |
			#( 1 2 58 59 61 366 45292 45292.25 2957003 ) do: [ :each |
				self assert: (calendar numberForDateAndTime: (calendar dateAt: each)) equals: each ] ]
]

{ #category : 'tests' }
XLSXCalendarTest >> testRefusesDatesBeforeTheFirstDay [

	self should: [ XLSXCalendar new numberForDate: (Date year: 1899 month: 12 day: 31) ] raise: XLSXValueError.
	self should: [ (XLSXCalendar new startsIn1904: true) numberForDate: (Date year: 1903 month: 1 day: 1) ] raise: XLSXValueError.
	self should: [ XLSXCalendar new numberForDate: (Date year: 10000 month: 1 day: 1) ] raise: XLSXValueError
]

{ #category : 'tests' }
XLSXCalendarTest >> testRoundsToMilliseconds [
	"A float cannot hold 12:00:01 of a day exactly."

	self assert: (XLSXCalendar new dateAt: 45292 + (43201 / 86400.0)) equals: (DateAndTime
			 year: 2024
			 month: 1
			 day: 1
			 hour: 12
			 minute: 0
			 second: 1
			 offset: Duration zero).
	self assert: (self dayAt: 45291.9999999999 in: XLSXCalendar new) equals: #( 2024 1 1 )
]
