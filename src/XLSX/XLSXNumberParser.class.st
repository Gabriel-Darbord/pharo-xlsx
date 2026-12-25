"
I read the numbers of a workbook. A number without a point and without an exponent is an integer, and the others are floats. The float is the nearest one to the text.

	XLSXNumberParser numberFrom: '42'.	""42""
	XLSXNumberParser numberFrom: '4.2E1'.	""42.0""
	XLSXNumberParser numberFrom: 'many'	""nil""
"
Class {
	#name : 'XLSXNumberParser',
	#superclass : 'Object',
	#classInstVars : [
		'powersOfTen'
	],
	#category : 'XLSX-Reading',
	#package : 'XLSX',
	#tag : 'Reading'
}

{ #category : 'private' }
XLSXNumberParser class >> exponentFrom: aString at: start to: stop [

	| index isNegative value digit |
	start > stop ifTrue: [ ^ nil ].
	index := start.
	isNegative := (aString at: index) = $-.
	(isNegative or: [ (aString at: index) = $+ ]) ifTrue: [ index := index + 1 ].
	(index > stop or: [ stop - index > 5 ]) ifTrue: [ ^ nil ].
	value := 0.
	index to: stop do: [ :each |
			digit := (aString at: each) charCode - 48.
			(digit between: 0 and: 9) ifFalse: [ ^ nil ].
			value := value * 10 + digit ].
	^ isNegative
		  ifTrue: [ value negated ]
		  ifFalse: [ value ]
]

{ #category : 'private' }
XLSXNumberParser class >> float: digits scale: anInteger isNegative: aBoolean [
	"One operation on two exact floats gives the nearest float. The other numbers go through a fraction."

	| float |
	float := digits = 0
		         ifTrue: [ 0.0 ]
		         ifFalse: [
				         (digits < 9007199254740992 and: [ anInteger between: -22 and: 22 ])
					         ifTrue: [
							         anInteger < 0
								         ifTrue: [ digits asFloat / (self powersOfTen at: anInteger negated + 1) ]
								         ifFalse: [ digits asFloat * (self powersOfTen at: anInteger + 1) ] ]
					         ifFalse: [ self slowFloat: digits scale: anInteger ] ].
	float isInfinite ifTrue: [ ^ nil ].
	^ aBoolean
		  ifTrue: [ float negated ]
		  ifFalse: [ float ]
]

{ #category : 'accessing' }
XLSXNumberParser class >> maximumSize [
	"A longer number is no number of a workbook, and it would take long to read."

	^ 1000
]

{ #category : 'parsing' }
XLSXNumberParser class >> numberFrom: aString [
	"The number, or nil when the string is no number or is too large for a float."

	| index stop isNegative digits scale exponent isFloat byte sawDigit |
	stop := aString size.
	index := 1.
	[ index <= stop and: [ (aString at: index) <= Character space ] ] whileTrue: [ index := index + 1 ].
	[ stop >= index and: [ (aString at: stop) <= Character space ] ] whileTrue: [ stop := stop - 1 ].
	(index > stop or: [ stop - index > self maximumSize ]) ifTrue: [ ^ nil ].
	isNegative := (aString at: index) = $-.
	(isNegative or: [ (aString at: index) = $+ ]) ifTrue: [ index := index + 1 ].
	digits := scale := exponent := 0.
	isFloat := sawDigit := false.
	[ index <= stop ] whileTrue: [
			byte := (aString at: index) charCode - 48.
			(byte >= 0 and: [ byte <= 9 ])
				ifTrue: [
						digits := digits * 10 + byte.
						sawDigit := true.
						isFloat ifTrue: [ scale := scale + 1 ] ]
				ifFalse: [
						(byte = -2 and: [ isFloat not ])
							ifTrue: [ isFloat := true ]
							ifFalse: [
									(sawDigit and: [ byte = 21 or: [ byte = 53 ] ]) ifFalse: [ ^ nil ].
									exponent := self exponentFrom: aString at: index + 1 to: stop.
									exponent ifNil: [ ^ nil ].
									isFloat := true.
									index := stop ] ].
			index := index + 1 ].
	sawDigit ifFalse: [ ^ nil ].
	isFloat ifFalse: [
			^ isNegative
				  ifTrue: [ digits negated ]
				  ifFalse: [ digits ] ].
	^ self float: digits scale: exponent - scale isNegative: isNegative
]

{ #category : 'private' }
XLSXNumberParser class >> powersOfTen [
	^ powersOfTen ifNil: [ powersOfTen := (0 to: 22) collect: [ :each | (10 raisedTo: each) asFloat ] ]
]

{ #category : 'private' }
XLSXNumberParser class >> slowFloat: digits scale: anInteger [
	"The scale is limited first, so that a hostile exponent makes no huge integer."

	| size |
	size := digits numberOfDigits + anInteger.
	size > 310 ifTrue: [ ^ Float infinity ].
	size < -330 ifTrue: [ ^ 0.0 ].
	^ (digits * (10 raisedTo: anInteger)) asFloat
]
