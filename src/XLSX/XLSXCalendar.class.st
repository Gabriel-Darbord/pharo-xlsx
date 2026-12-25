"
I convert between the numbers of the days in a workbook and dates. Most workbooks count from 1 January 1900 and believe that 1900 had a 29 February, which is the day 60. Some count from 1 January 1904.

The dates have no time zone in a workbook. I answer them with the offset zero. A number under 1 has no day, so I answer a time. I answer the number itself when it is no date: the day 60, a negative number, or a day after the year 9999.

	XLSXCalendar new dateAt: 45292.5.	""2024-01-01T12:00:00+00:00""
	XLSXCalendar new numberForDate: Date today
"
Class {
	#name : 'XLSXCalendar',
	#superclass : 'Object',
	#instVars : [
		'startsIn1904'
	],
	#category : 'XLSX-Model',
	#package : 'XLSX',
	#tag : 'Model'
}

{ #category : 'converting' }
XLSXCalendar >> dateAt: aNumber [
	"The date, or the time when the number has no day. Answer the number itself when no date stands for it."

	| milliseconds day |
	(aNumber < 0 or: [ aNumber >= (self maximumDay + 1) ]) ifTrue: [ ^ aNumber ].
	day := aNumber truncated.
	milliseconds := (aNumber - day * 86400000) rounded.
	milliseconds = 86400000 ifTrue: [
			day := day + 1.
			milliseconds := 0 ].
	day = 0 ifTrue: [ ^ self timeAt: milliseconds ].
	((day = 60 and: [ startsIn1904 not ]) or: [ day > self maximumDay ]) ifTrue: [ ^ aNumber ].
	^ DateAndTime new
		  setJdn: (self julianDayOf: day)
		  seconds: milliseconds // 1000
		  nano: milliseconds \\ 1000 * 1000000
		  offset: Duration zero
]

{ #category : 'converting' }
XLSXCalendar >> durationAt: aNumber [

	^ Duration milliSeconds: (aNumber * 86400000) rounded
]

{ #category : 'initialization' }
XLSXCalendar >> initialize [

	super initialize.
	startsIn1904 := false
]

{ #category : 'private' }
XLSXCalendar >> julianDayOf: aDay [
	"The calendar of 1900 has one day too many, its day 60."

	startsIn1904 ifTrue: [ ^ 2416481 + aDay ].
	^ aDay < 60
		  ifTrue: [ 2415020 + aDay ]
		  ifFalse: [ 2415019 + aDay ]
]

{ #category : 'accessing' }
XLSXCalendar >> maximumDay [
	"31 December 9999."

	^ startsIn1904
		  ifTrue: [ 2957003 ]
		  ifFalse: [ 2958465 ]
]

{ #category : 'converting' }
XLSXCalendar >> numberForDate: aDate [
	"The number of the day, from 1. The day 0 would come back as a time."

	| julianDay day |
	julianDay := aDate julianDayNumber.
	day := julianDay - (startsIn1904
		        ifTrue: [ 2416481 ]
		        ifFalse: [
				        julianDay < 2415080
					        ifTrue: [ 2415020 ]
					        ifFalse: [ 2415019 ] ]).
	(day between: 1 and: self maximumDay) ifFalse: [
			XLSXValueError signal: ('The workbook cannot hold the date {1}: its calendar starts in {2}.' format: {
						 aDate printString.
						 (startsIn1904
							  ifTrue: [ 1904 ]
							  ifFalse: [ 1900 ]) }) ].
	^ day
]

{ #category : 'converting' }
XLSXCalendar >> numberForDateAndTime: aDateAndTime [
	"The date and the time that the object shows, without its offset, since a workbook has no time zone."

	| nanoseconds day |
	day := self numberForDate: (Date year: aDateAndTime year month: aDateAndTime month day: aDateAndTime dayOfMonth).
	nanoseconds := aDateAndTime asTime asNanoSeconds.
	^ nanoseconds = 0
		  ifTrue: [ day ]
		  ifFalse: [ (day + (nanoseconds / 86400000000000)) asFloat ]
]

{ #category : 'accessing' }
XLSXCalendar >> startsIn1904 [
	^ startsIn1904
]

{ #category : 'initialization' }
XLSXCalendar >> startsIn1904: aBoolean [

	startsIn1904 := aBoolean
]

{ #category : 'private' }
XLSXCalendar >> timeAt: milliseconds [

	^ Time seconds: milliseconds // 1000 nanoSeconds: milliseconds \\ 1000 * 1000000
]
