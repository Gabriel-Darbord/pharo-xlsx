"
I am an error that a cell shows, such as #DIV/0! after a division by zero. I am a value like another one, not an exception.

	XLSXErrorValue code: '#N/A'.
	(sheet at: 'B2') isXLSXErrorValue
"
Class {
	#name : 'XLSXErrorValue',
	#superclass : 'Object',
	#instVars : [
		'code'
	],
	#category : 'XLSX-Model',
	#package : 'XLSX',
	#tag : 'Model'
}

{ #category : 'instance creation' }
XLSXErrorValue class >> code: aString [

	^ self new setCode: aString
]

{ #category : 'comparing' }
XLSXErrorValue >> = anObject [

	^ self species = anObject species and: [ code = anObject code ]
]

{ #category : 'converting' }
XLSXErrorValue >> asXLSXContentIn: aCalendar [

	^ XLSXContent type: #e text: code
]

{ #category : 'accessing' }
XLSXErrorValue >> code [
	^ code
]

{ #category : 'comparing' }
XLSXErrorValue >> hash [

	^ code hash
]

{ #category : 'testing' }
XLSXErrorValue >> isXLSXErrorValue [

	^ true
]

{ #category : 'printing' }
XLSXErrorValue >> printOn: aStream [

	aStream nextPutAll: code
]

{ #category : 'initialization' }
XLSXErrorValue >> setCode: aString [

	code := aString
]
