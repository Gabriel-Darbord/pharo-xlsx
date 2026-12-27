"
I cut a formula into words, to find the references in it. I do not compute it.

	XLSXFormulaScanner tokensOf: 'SUM(A1:B2)*2'
"
Class {
	#name : 'XLSXFormulaScanner',
	#superclass : 'Object',
	#instVars : [
		'source',
		'position',
		'tokens'
	],
	#category : 'XLSX-Formulas',
	#package : 'XLSX',
	#tag : 'Formulas'
}

{ #category : 'accessing' }
XLSXFormulaScanner class >> errorCodes [

	^ #( '#DIV/0!' '#N/A' '#NAME?' '#NULL!' '#NUM!' '#REF!' '#VALUE!' '#GETTING_DATA' '#SPILL!' '#CALC!' '#FIELD!' '#BLOCKED!'
	     '#CONNECT!' '#UNKNOWN!' '#BUSY!' )
]

{ #category : 'scanning' }
XLSXFormulaScanner class >> textOf: tokens [

	^ String streamContents: [ :stream | tokens do: [ :each | stream nextPutAll: each text ] ]
]

{ #category : 'scanning' }
XLSXFormulaScanner class >> tokensOf: aString [

	^ (self new setSource: aString) tokens
]

{ #category : 'scanning' }
XLSXFormulaScanner class >> translate: aString byRows: rows columns: columns [
	"The formula as it is after it is copied so many rows down and columns to the right."

	^ self textOf: ((self tokensOf: aString) collect: [ :each | each movedByRows: rows columns: columns ])
]

{ #category : 'private' }
XLSXFormulaScanner >> add: aSymbol upTo: stop [
	"Add the word from the current place, which takes at least one character."

	self add: aSymbol upTo: stop prefix: nil
]

{ #category : 'private' }
XLSXFormulaScanner >> add: aSymbol upTo: stop prefix: aPrefix [

	| end |
	end := (stop max: position) min: source size.
	tokens add: (XLSXFormulaToken kind: aSymbol text: (source copyFrom: position to: end) prefix: aPrefix).
	position := end + 1
]

{ #category : 'private' }
XLSXFormulaScanner >> characterAt: anIndex [
	"A space stands for what is after the end."

	^ anIndex <= source size
		  ifTrue: [ source at: anIndex ]
		  ifFalse: [ Character space ]
]

{ #category : 'private' }
XLSXFormulaScanner >> endOfBracketsFrom: start [
	"The place of the bracket that closes the one at the start. An apostrophe makes the next bracket a letter of a name."

	| index depth character |
	index := start.
	depth := 0.
	[ index <= source size ] whileTrue: [
			character := source at: index.
			character = $' ifTrue: [ index := index + 1 ].
			character = $[ ifTrue: [ depth := depth + 1 ].
			character = $] ifTrue: [
					depth := depth - 1.
					depth = 0 ifTrue: [ ^ index ] ].
			index := index + 1 ].
	^ source size
]

{ #category : 'private' }
XLSXFormulaScanner >> endOfQuote: aQuote from: start [
	"The place of the last quote. Two quotes together are one inside the text."

	| index |
	index := start + 1.
	[ index <= source size ] whileTrue: [
			(source at: index) = aQuote ifTrue: [
					(self characterAt: index + 1) = aQuote ifFalse: [ ^ index ].
					index := index + 1 ].
			index := index + 1 ].
	^ source size
]

{ #category : 'private' }
XLSXFormulaScanner >> endOfWordFrom: start [

	| index |
	index := start.
	[ index <= source size and: [ self isWordCharacter: (source at: index) ] ] whileTrue: [ index := index + 1 ].
	^ index - 1
]

{ #category : 'private' }
XLSXFormulaScanner >> isWordCharacter: aCharacter [

	^ aCharacter isLetter or: [ aCharacter isDigit or: [ aCharacter charCode > 127 or: [ '_.$\?' includes: aCharacter ] ] ]
]

{ #category : 'scanning' }
XLSXFormulaScanner >> scanAfterPrefixTo: mark [
	"The exclamation mark is at my argument. After it there is a reference, a name or an error."

	| prefix stop |
	prefix := source copyFrom: position to: mark.
	(self scanReferenceFrom: mark + 1 prefix: prefix) ifTrue: [ ^ self ].
	(self characterAt: mark + 1) = $# ifTrue: [
			self class errorCodes
				detect: [ :each | source hasXLSXText: each at: mark + 1 ]
				ifFound: [ :code | ^ self add: #error upTo: mark + code size prefix: prefix ] ].
	stop := self endOfWordFrom: mark + 1.
	(self characterAt: stop + 1) = $( ifTrue: [ ^ self add: #function upTo: stop prefix: prefix ].
	(self characterAt: stop + 1) = $[ ifTrue: [ ^ self add: #table upTo: (self endOfBracketsFrom: stop + 1) prefix: prefix ].
	self add: #name upTo: stop prefix: prefix
]

{ #category : 'scanning' }
XLSXFormulaScanner >> scanError [

	| code |
	code := self class errorCodes
		        detect: [ :each | source hasXLSXText: each at: position ]
		        ifNone: [ ^ self add: #operator upTo: position ].
	self add: #error upTo: position + code size - 1
]

{ #category : 'scanning' }
XLSXFormulaScanner >> scanPrefixOrTable [
	"A quoted name of a sheet, the number of another workbook in brackets, or a column of a table such as [@Price]."

	| stop |
	stop := (source at: position) = $'
		        ifTrue: [ self endOfQuote: $' from: position ]
		        ifFalse: [ self endOfWordFrom: (self endOfBracketsFrom: position) + 1 ].
	(self characterAt: stop + 1) = $! ifTrue: [ ^ self scanAfterPrefixTo: stop + 1 ].
	((self characterAt: stop + 1) = $: and: [ (source at: position) = $[ ]) ifTrue: [
			| end |
			end := self endOfWordFrom: stop + 2.
			(self characterAt: end + 1) = $! ifTrue: [ ^ self scanAfterPrefixTo: end + 1 ] ].
	self
		add: ((source at: position) = $'
				 ifTrue: [ #operator ]
				 ifFalse: [ #table ])
		upTo: stop
]

{ #category : 'scanning' }
XLSXFormulaScanner >> scanReferenceFrom: start prefix: aString [
	"Add a reference such as B2, B2:C3, B:C or 2:3, and answer true. Answer false when there is none."

	| stop first last end |
	stop := self endOfWordFrom: start.
	first := XLSXFormulaCorner from: (source copyFrom: start to: stop).
	first ifNil: [ ^ false ].
	(self characterAt: stop + 1) = $: ifTrue: [
			end := self endOfWordFrom: stop + 2.
			last := XLSXFormulaCorner from: (source copyFrom: stop + 2 to: end).
			(last isNotNil and: [
					 (last row isNil ~= first row isNil or: [ last column isNil ~= first column isNil ]) or: [
						 '([!' includes: (self characterAt: end + 1) ] ]) ifTrue: [ last := nil ] ].
	(last isNil and: [ first isCell not or: [ '([' includes: (self characterAt: stop + 1) ] ]) ifTrue: [ ^ false ].
	stop := last ifNil: [ stop ] ifNotNil: [ end ].
	tokens add: (XLSXFormulaReference
			 prefix: aString
			 first: first
			 last: last
			 text: (source copyFrom: position to: stop)).
	position := stop + 1.
	^ true
]

{ #category : 'scanning' }
XLSXFormulaScanner >> scanToken [

	| character |
	character := source at: position.
	character = $" ifTrue: [ ^ self add: #string upTo: (self endOfQuote: $" from: position) ].
	(character = $' or: [ character = $[ ]) ifTrue: [ ^ self scanPrefixOrTable ].
	character = $# ifTrue: [ ^ self scanError ].
	(self isWordCharacter: character) ifTrue: [ ^ self scanWord ].
	self add: #operator upTo: position
]

{ #category : 'scanning' }
XLSXFormulaScanner >> scanWord [

	| stop next |
	stop := self endOfWordFrom: position.
	next := self characterAt: stop + 1.
	next = $! ifTrue: [ ^ self scanAfterPrefixTo: stop + 1 ].
	next = $: ifTrue: [
			| end |
			end := self endOfWordFrom: stop + 2.
			(end > (stop + 1) and: [ (self characterAt: end + 1) = $! ]) ifTrue: [ ^ self scanAfterPrefixTo: end + 1 ] ].
	next = $( ifTrue: [ ^ self add: #function upTo: stop ].
	next = $[ ifTrue: [ ^ self add: #table upTo: (self endOfBracketsFrom: stop + 1) ].
	(self scanReferenceFrom: position prefix: nil) ifTrue: [ ^ self ].
	self
		add: ((source at: position) isDigit
				 ifTrue: [ #number ]
				 ifFalse: [ #name ])
		upTo: stop
]

{ #category : 'initialization' }
XLSXFormulaScanner >> setSource: aString [

	source := aString.
	position := 1.
	tokens := OrderedCollection new.
	[ position <= source size ] whileTrue: [ self scanToken ]
]

{ #category : 'accessing' }
XLSXFormulaScanner >> tokens [

	^ tokens
]
