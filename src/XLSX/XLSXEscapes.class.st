"
I change the characters that a workbook cannot hold as they are. XML has no control characters, so the format writes them as _x0007_, and writes _x005F_ for the underscore of a text that looks like that.

	XLSXEscapes encode: (String with: Character cr).	""'_x000D_'""
	XLSXEscapes decode: '_x000D_'.	""a carriage return""
"
Class {
	#name : 'XLSXEscapes',
	#superclass : 'Object',
	#category : 'XLSX-XML',
	#package : 'XLSX',
	#tag : 'XML'
}

{ #category : 'private' }
XLSXEscapes class >> codeIn: aString at: index [

	^ (index + 2 to: index + 5) inject: 0 into: [ :sum :each | sum * 16 + (aString at: each) asUppercase digitValue ]
]

{ #category : 'converting' }
XLSXEscapes class >> decode: aString [

	| index |
	index := self nextEscapeIn: aString from: 1.
	index = 0 ifTrue: [ ^ aString ].
	^ String streamContents: [ :stream |
			  | position |
			  position := 1.
			  [ index = 0 ] whileFalse: [
					  | code |
					  code := self codeIn: aString at: index.
					  stream next: index - position putAll: aString startingAt: position.
					  (self isSurrogate: code)
						  ifTrue: [ stream next: 7 putAll: aString startingAt: index ]
						  ifFalse: [ stream nextPut: (Character value: code) ].
					  position := index + 7.
					  index := self nextEscapeIn: aString from: position ].
			  stream next: aString size - position + 1 putAll: aString startingAt: position ]
]

{ #category : 'converting' }
XLSXEscapes class >> encode: aString [
	"The same string when it has nothing to change, which is the usual case."

	| escape |
	escape := self nextEscapeIn: aString from: 1.
	(escape = 0 and: [ aString noneSatisfy: [ :each | self needsEscape: each ] ]) ifTrue: [ ^ aString ].
	^ String streamContents: [ :stream |
			  aString doWithIndex: [ :each :index |
					  | isEscape |
					  isEscape := index = escape.
					  isEscape ifTrue: [ escape := self nextEscapeIn: aString from: index + 1 ].
					  (isEscape or: [ self needsEscape: each ])
						  ifTrue: [ self write: each on: stream ]
						  ifFalse: [ stream nextPut: each ] ] ]
]

{ #category : 'testing' }
XLSXEscapes class >> isEscapeIn: aString at: index [

	^ index + 6 <= aString size and: [
			  (aString at: index + 1) = $x and: [
					  (aString at: index + 6) = $_ and: [
						  (index + 2 to: index + 5) allSatisfy: [ :each | '0123456789ABCDEFabcdef' includes: (aString at: each) ] ] ] ]
]

{ #category : 'testing' }
XLSXEscapes class >> isSurrogate: anInteger [

	^ anInteger between: 16rD800 and: 16rDFFF
]

{ #category : 'testing' }
XLSXEscapes class >> needsEscape: aCharacter [

	| code |
	code := aCharacter charCode.
	code < 32 ifTrue: [ ^ code ~= 9 and: [ code ~= 10 ] ].
	^ code >= 16rD800 and: [ code <= 16rDFFF or: [ code = 16rFFFE or: [ code = 16rFFFF ] ] ]
]

{ #category : 'private' }
XLSXEscapes class >> nextEscapeIn: aString from: start [
	"The index of the next _xHHHH_, or 0."

	| index |
	index := start - 1.
	[ (index := aString indexOf: $_ startingAt: index + 1) = 0 ] whileFalse: [
		(self isEscapeIn: aString at: index) ifTrue: [ ^ index ] ].
	^ 0
]

{ #category : 'private' }
XLSXEscapes class >> write: aCharacter on: aStream [

	(self isSurrogate: aCharacter charCode) ifTrue: [
		XLSXValueError signal: 'The text has half of a character, which a workbook cannot hold.' ].
	aStream
		nextPutAll: '_x';
		nextPutAll: ((aCharacter charCode printStringBase: 16) padLeftTo: 4 with: $0);
		nextPut: $_
]
