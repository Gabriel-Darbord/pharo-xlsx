"
I write what the library reads in workbooks as lines of text, so that a script can compare it with the reading of another program. The folder `checks` of the repository has the scripts.

	XLSXDump dumpFolder: '/tmp/workbooks' asFileReference to: '/tmp/dumps' asFileReference
"
Class {
	#name : 'XLSXDump',
	#superclass : 'Object',
	#instVars : [
		'stream'
	],
	#category : 'XLSX-Checks-Checks',
	#package : 'XLSX-Checks',
	#tag : 'Checks'
}

{ #category : 'dumping' }
XLSXDump class >> dumpFolder: aFolder to: anotherFolder [
	"Write a file of lines for each workbook of the folder."

	anotherFolder ensureCreateDirectory.
	aFolder files select: [ :each | #( 'xlsx' 'xlsm' ) includes: each extension ] thenDo: [ :each |
			(anotherFolder / (each basename , '.txt'))
				ensureDelete;
				writeStreamDo: [ :stream | (self on: stream) dumpFile: each ] ]
]

{ #category : 'dumping' }
XLSXDump class >> on: aStream [

	^ self new stream: aStream
]

{ #category : 'dumping' }
XLSXDump >> dump: aWorkbook [

	aWorkbook names do: [ :each |
			self line: {
					'N'.
					(each sheet ifNil: [ '' ] ifNotNil: [ :only | only name ]).
					each name.
					each formula } ].
	aWorkbook sheets do: [ :each | self dumpSheet: each ]
]

{ #category : 'dumping' }
XLSXDump >> dumpCell: aCell [

	| value formula |
	[
		value := aCell value.
		formula := self formulaOf: aCell ]
		on: XLSXError
		do: [ :error |
				^ self line: {
						  'E'.
						  error class name.
						  error messageText asString.
						  aCell reference asString } ].
	(value isNil and: [ aCell hasFormula not ]) ifTrue: [ ^ self ].
	self line: {
			'C'.
			aCell reference asString.
			(self kindOf: value).
			(self shortened: (self textOf: value)).
			aCell style numberFormat code.
			formula }
]

{ #category : 'dumping' }
XLSXDump >> dumpFile: aFileReference [

	[ self dump: (XLSXWorkbook fromFile: aFileReference) ]
		on: Error
		do: [ :error |
				self line: {
						'E'.
						error class name.
						error messageText asString } ]
]

{ #category : 'dumping' }
XLSXDump >> dumpSheet: aSheet [
	"An error in a sheet does not hide the others."

	self line: {
			'S'.
			aSheet name.
			aSheet state }.
	[
		aSheet cellsDo: [ :each | self dumpCell: each ].
		self line: {
				'M'.
				(' ' join: (aSheet mergedAreas collect: [ :each | each asString ] as: Array) sort) } ]
		on: Error
		do: [ :error |
				self line: {
						'E'.
						error class name.
						error messageText asString } ]
]

{ #category : 'private' }
XLSXDump >> field: aString [
	"A backslash hides the characters that separate lines and fields."

	aString do: [ :each |
			| code |
			code := each charCode.
			(code < 32 or: [ code = 92 or: [ (code between: 127 and: 160) or: [ code between: 16rD800 and: 16rDFFF ] ] ])
				ifTrue: [
						stream
							nextPutAll: '\x';
							nextPutAll: ((code printStringBase: 16) asLowercase padLeftTo: 4 with: $0) ]
				ifFalse: [ stream nextPut: each ] ]
]

{ #category : 'private' }
XLSXDump >> formulaOf: aCell [

	^ aCell hasFormula
		  ifTrue: [ '={1}' format: { (aCell formula ifNil: [ '' ]) } ]
		  ifFalse: [ '' ]
]

{ #category : 'private' }
XLSXDump >> kindOf: anObject [

	anObject ifNil: [ ^ 'none' ].
	anObject isString ifTrue: [ ^ 'string' ].
	(anObject isKindOf: Boolean) ifTrue: [ ^ 'boolean' ].
	anObject isInteger ifTrue: [ ^ 'integer' ].
	anObject isFloat ifTrue: [ ^ 'float' ].
	anObject isXLSXErrorValue ifTrue: [ ^ 'error' ].
	(anObject isKindOf: DateAndTime) ifTrue: [ ^ 'date' ].
	^ (anObject isKindOf: Time)
		  ifTrue: [ 'time' ]
		  ifFalse: [ 'duration' ]
]

{ #category : 'private' }
XLSXDump >> line: strings [

	strings do: [ :each | self field: each asString ] separatedBy: [ stream tab ].
	stream lf
]

{ #category : 'private' }
XLSXDump >> shortened: aString [
	"A cell of Excel holds 32767 characters. A longer string, which only a hostile file has, is written by its size."

	^ aString size > 32767
		  ifTrue: [
				  '{1} characters from {2}' format: {
						  aString size.
						  (aString first: 50) } ]
		  ifFalse: [ aString ]
]

{ #category : 'accessing' }
XLSXDump >> stream: aStream [

	stream := aStream
]

{ #category : 'private' }
XLSXDump >> textOf: anObject [
	"Floats are written by their bits, and dates by their milliseconds since 1901."

	anObject ifNil: [ ^ '' ].
	anObject isFloat ifTrue: [ ^ (anObject asIEEE64BitWord printStringBase: 16) asLowercase padLeftTo: 16 with: $0 ].
	(anObject isKindOf: DateAndTime) ifTrue: [
		^ (anObject julianDayNumber - 2415386 * 86400000 + (anObject asTime asNanoSeconds // 1000000)) printString ].
	(anObject isKindOf: Time) ifTrue: [ ^ (anObject asNanoSeconds // 1000000) printString ].
	(anObject isKindOf: Duration) ifTrue: [ ^ anObject asMilliSeconds printString ].
	^ anObject asString
]
