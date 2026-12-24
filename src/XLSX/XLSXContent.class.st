"
I am what a cell gets when an object is put in it: a type and a text of the format. A date, a time and a duration also need a number format, since the cell holds only a number.

	(42 asXLSXContentIn: XLSXCalendar new) text.	""'42'""
	(Date today asXLSXContentIn: XLSXCalendar new) numberFormat code	""'yyyy-mm-dd'""
"
Class {
	#name : 'XLSXContent',
	#superclass : 'Object',
	#instVars : [
		'type',
		'text',
		'numberFormat',
		'formula'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'instance creation' }
XLSXContent class >> empty [

	^ self type: #n text: nil
]

{ #category : 'instance creation' }
XLSXContent class >> float: aFloat [

	aFloat isFinite ifFalse: [ XLSXValueError signal: ('A cell cannot hold {1}.' format: { aFloat printString }) ].
	^ self type: #n text: aFloat printString
]

{ #category : 'instance creation' }
XLSXContent class >> formula: aString [

	^ self new setFormula: aString
]

{ #category : 'instance creation' }
XLSXContent class >> integer: anInteger [
	"A cell holds a number as a float. A large integer that would lose digits is refused."

	(anInteger abs < (10 raisedTo: 308) and: [ anInteger asFloat truncated = anInteger ]) ifFalse: [
		XLSXValueError signal: ('A cell cannot hold {1} without losing digits: put its string.' format: { anInteger printString }) ].
	^ self type: #n text: anInteger printString
]

{ #category : 'instance creation' }
XLSXContent class >> maximumStringSize [
	"Excel cuts a longer string when it opens the file."

	^ 32767
]

{ #category : 'instance creation' }
XLSXContent class >> number: aNumber format: aString [

	^ self new setType: #n text: aNumber printString numberFormat: (XLSXNumberFormat code: aString)
]

{ #category : 'instance creation' }
XLSXContent class >> string: aString [
	"The string is written in the cell itself, so that the strings that cells share stay as they are."

	aString size > self maximumStringSize ifTrue: [
			XLSXValueError signal: ('A cell holds at most {1} characters. The string has {2}.' format: {
						 self maximumStringSize.
						 aString size }) ].
	^ self type: #inlineStr text: (XLSXEscapes encode: aString asString)
]

{ #category : 'instance creation' }
XLSXContent class >> type: aSymbol text: aString [

	^ self new setType: aSymbol text: aString numberFormat: nil
]

{ #category : 'accessing' }
XLSXContent >> formula [
	"The text of the formula, or nil."

	^ formula
]

{ #category : 'testing' }
XLSXContent >> hasFormula [

	^ formula isNotNil
]

{ #category : 'testing' }
XLSXContent >> isEmpty [

	^ text isNil and: [ formula isNil ]
]

{ #category : 'testing' }
XLSXContent >> isShownBy: aNumberFormat [
	"Whether a cell with this format gives back the same kind of object."

	^ numberFormat isNil or: [
		  aNumberFormat isDate = numberFormat isDate and: [ aNumberFormat isDuration = numberFormat isDuration ] ]
]

{ #category : 'accessing' }
XLSXContent >> numberFormat [
	"The format that shows me as what I am, or nil when any format does."

	^ numberFormat
]

{ #category : 'initialization' }
XLSXContent >> setFormula: aString [

	type := #n.
	formula := aString
]

{ #category : 'initialization' }
XLSXContent >> setType: aSymbol text: aString numberFormat: aNumberFormat [

	type := aSymbol.
	text := aString.
	numberFormat := aNumberFormat
]

{ #category : 'accessing' }
XLSXContent >> text [
	"The text that the file gets, or nil for no value."

	^ text
]

{ #category : 'accessing' }
XLSXContent >> type [

	^ type
]
