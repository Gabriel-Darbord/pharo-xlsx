"
I am the format of a number, such as 0.00 or yyyy-mm-dd. I say whether the number is a date, a duration or only a number.

	(XLSXNumberFormat code: 'dd/mm/yyyy') isDate.	""true""
	(XLSXNumberFormat code: '[h]:mm') isDuration	""true""
"
Class {
	#name : 'XLSXNumberFormat',
	#superclass : 'Object',
	#instVars : [
		'code',
		'isDate',
		'isDuration'
	],
	#classInstVars : [
		'builtInCodes'
	],
	#category : 'XLSX-Styles',
	#package : 'XLSX',
	#tag : 'Styles'
}

{ #category : 'accessing' }
XLSXNumberFormat class >> builtInCodeAt: anInteger [

	^ self builtInCodes at: anInteger ifAbsent: [ nil ]
]

{ #category : 'accessing' }
XLSXNumberFormat class >> builtInCodes [
	"The formats that a workbook uses by their number, without writing them."

	^ builtInCodes ifNil: [ builtInCodes := self computeBuiltInCodes ]
]

{ #category : 'instance creation' }
XLSXNumberFormat class >> code: aString [

	^ self new setCode: aString
]

{ #category : 'accessing' }
XLSXNumberFormat class >> computeBuiltInCodes [
	"The numbers 27 to 36 and 50 to 58 are dates or times, and their look depends on the language of Excel."

	| codes |
	codes := Dictionary newFromPairs:
		         #( 0 'General' 1 '0' 2 '0.00' 3 '#,##0' 4 '#,##0.00' 5 '"$"#,##0_);\("$"#,##0\)' 6 '"$"#,##0_);[Red]\("$"#,##0\)'
		            7 '"$"#,##0.00_);\("$"#,##0.00\)' 8 '"$"#,##0.00_);[Red]\("$"#,##0.00\)' 9 '0%' 10 '0.00%' 11 '0.00E+00' 12 '# ?/?'
		            13 '# ??/??' 14 'mm-dd-yy' 15 'd-mmm-yy' 16 'd-mmm' 17 'mmm-yy' 18 'h:mm AM/PM' 19 'h:mm:ss AM/PM' 20 'h:mm' 21 'h:mm:ss'
		            22 'm/d/yy h:mm' 37 '#,##0_);\(#,##0\)' 38 '#,##0_);[Red]\(#,##0\)' 39 '#,##0.00_);\(#,##0.00\)'
		            40 '#,##0.00_);[Red]\(#,##0.00\)' 41 '_(* #,##0_);_(* \(#,##0\);_(* "-"_);_(@_)'
		            42 '_("$"* #,##0_);_("$"* \(#,##0\);_("$"* "-"_);_(@_)' 43 '_(* #,##0.00_);_(* \(#,##0.00\);_(* "-"??_);_(@_)'
		            44 '_("$"* #,##0.00_);_("$"* \(#,##0.00\);_("$"* "-"??_);_(@_)'
		            45 'mm:ss' 46 '[h]:mm:ss' 47 'mmss.0' 48 '##0.0E+0' 49 '@' ).
	#( 27 28 29 30 31 34 35 36 50 51 52 53 54 57 58 ) do: [ :each | codes at: each put: 'yyyy/m/d' ].
	#( 32 33 55 56 ) do: [ :each | codes at: each put: 'h:mm:ss' ].
	^ codes
]

{ #category : 'private' }
XLSXNumberFormat >> after: aCharacter from: start [

	| index |
	index := code indexOf: aCharacter startingAt: start.
	^ index = 0
		  ifTrue: [ code size + 1 ]
		  ifFalse: [ index + 1 ]
]

{ #category : 'accessing' }
XLSXNumberFormat >> code [
	^ code
]

{ #category : 'accessing' }
XLSXNumberFormat >> isDate [
	^ isDate
]

{ #category : 'accessing' }
XLSXNumberFormat >> isDuration [
	^ isDuration
]

{ #category : 'printing' }
XLSXNumberFormat >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: code;
		nextPut: $)
]

{ #category : 'private' }
XLSXNumberFormat >> scan [
	"Only the first section, which is the one of positive numbers, says whether the number is a date. A letter in quotes, or after a backslash, an underscore or a star, is no part of a date."

	| index character |
	index := 1.
	[ index <= code size ] whileTrue: [
			character := code at: index.
			character = $; ifTrue: [ ^ self ].
			index := character = $"
				         ifTrue: [ self after: $" from: index + 1 ]
				         ifFalse: [
						         character = $[
							         ifTrue: [ self scanBracketsFrom: index ]
							         ifFalse: [
									         ('\_*' includes: character)
										         ifTrue: [ index + 2 ]
										         ifFalse: [
												         ('ymdhsYMDHS' includes: character) ifTrue: [ isDate := true ].
												         index + 1 ] ] ] ]
]

{ #category : 'private' }
XLSXNumberFormat >> scanBracketsFrom: start [
	"Brackets hold a colour, a language, a condition, or the hours, minutes or seconds of a duration, as in [h]:mm."

	| next letters |
	next := self after: $] from: start + 1.
	letters := (code copyFrom: start + 1 to: next - 2) asLowercase.
	(#( 'h' 'hh' 'm' 'mm' 's' 'ss' ) includes: letters) ifTrue: [ isDate := isDuration := true ].
	^ next
]

{ #category : 'initialization' }
XLSXNumberFormat >> setCode: aString [

	code := aString.
	isDate := isDuration := false.
	self scan
]
