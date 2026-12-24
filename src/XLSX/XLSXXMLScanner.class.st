"
I read an XML document from its UTF-8 bytes, one token at a time. I know where each token is in the bytes, so an edit can replace a few of them and keep the others.

I read from an array that holds the whole document, or from a stream that gives it a buffer at a time. I refuse a document type, because the entities that it declares can fill the memory or read files.

	scanner := XLSXXMLScanner on: '<row r=""3""><c/></row>' utf8Encoded.
	scanner next.	""#start""
	scanner name.	""#row""
	scanner attributeAt: #r.	""'3'""
	scanner next.	""#start, of the element c""
	scanner next.	""#end, of the element c""

The kinds of tokens are #start, #end and #text. I answer nil after the last one.
"
Class {
	#name : 'XLSXXMLScanner',
	#superclass : 'Object',
	#instVars : [
		'bytes',
		'position',
		'limit',
		'stream',
		'base',
		'tokenIndex',
		'kind',
		'name',
		'isEmpty',
		'endIsPending',
		'openNames',
		'rootIsDone',
		'attributeCount',
		'attributeNames',
		'attributeStarts',
		'attributeStops',
		'attributePlain',
		'valueStart',
		'valueStop',
		'valueIsPlain',
		'valueIsRaw',
		'names',
		'maximumDepth',
		'rowOfAddress',
		'source'
	],
	#category : 'XLSX-XML',
	#package : 'XLSX',
	#tag : 'XML'
}

{ #category : 'encoding' }
XLSXXMLScanner class >> encodingOf: aByteArray [

	| declaration range encoding |
	(aByteArray beginsWith: #[ 16rFE 16rFF ]) ifTrue: [ ^ 'utf-16be' ].
	(aByteArray beginsWith: #[ 16rFF 16rFE ]) ifTrue: [ ^ 'utf-16le' ].
	(aByteArray beginsWith: #[ 0 16r3C ]) ifTrue: [ ^ 'utf-16be' ].
	(aByteArray beginsWith: #[ 16r3C 0 ]) ifTrue: [ ^ 'utf-16le' ].
	declaration := (aByteArray first: (200 min: aByteArray size)) asString.
	(declaration includesSubstring: '<?xml') ifFalse: [ ^ 'utf-8' ].
	declaration := declaration copyUpTo: $>.
	range := self rangeOfEncodingIn: declaration.
	range isEmpty ifTrue: [ ^ 'utf-8' ].
	encoding := (declaration copyFrom: range first to: range last) asLowercase.
	^ (#( 'utf8' 'us-ascii' 'ascii' ) includes: encoding)
		  ifTrue: [ 'utf-8' ]
		  ifFalse: [ encoding ]
]

{ #category : 'accessing' }
XLSXXMLScanner class >> maximumAttributes [
	"No workbook comes near this number for one element."

	^ 1000
]

{ #category : 'instance creation' }
XLSXXMLScanner class >> on: aByteArray [

	^ self new setBytes: (self utf8From: aByteArray)
]

{ #category : 'instance creation' }
XLSXXMLScanner class >> onStream: aMemberStream [
	"The stream is read a buffer at a time, by #readInto:startingAt:count:."

	^ self new setStream: aMemberStream
]

{ #category : 'encoding' }
XLSXXMLScanner class >> rangeOfEncodingIn: aDeclaration [
	"The places of the name of the encoding, without its quotes."

	| start stop |
	start := aDeclaration findString: 'encoding'.
	start = 0 ifTrue: [ ^ 1 to: 0 ].
	[ start <= aDeclaration size and: [ ('"''' includes: (aDeclaration at: start)) not ] ] whileTrue: [ start := start + 1 ].
	start > aDeclaration size ifTrue: [ ^ 1 to: 0 ].
	stop := aDeclaration indexOf: (aDeclaration at: start) startingAt: start + 1.
	^ start + 1 to: stop - 1
]

{ #category : 'encoding' }
XLSXXMLScanner class >> utf8From: aByteArray [
	"The same document in UTF-8, the encoding of nearly every workbook. Its declaration then says so too."

	| encoding decoded declaration |
	encoding := self encodingOf: aByteArray.
	encoding = 'utf-8' ifTrue: [ ^ aByteArray ].
	decoded := [ (ZnCharacterEncoder newForEncoding: encoding) decodeBytes: aByteArray ]
		           on: Error
		           do: [ XLSXFormatError signal: ('The XML cannot be read in the encoding that it declares, {1}.' format: { encoding }) ].
	(decoded isNotEmpty and: [ decoded first charCode = 16rFEFF ]) ifTrue: [ decoded := decoded allButFirst ].
	(decoded beginsWith: '<?xml') ifTrue: [
			declaration := decoded copyUpTo: $>.
			decoded := (self withoutEncoding: declaration) , (decoded allButFirst: declaration size) ].
	^ decoded utf8Encoded
]

{ #category : 'encoding' }
XLSXXMLScanner class >> withoutEncoding: aDeclaration [
	"Without an encoding, a document is in UTF-8."

	| range |
	range := self rangeOfEncodingIn: aDeclaration.
	range isEmpty ifTrue: [ ^ aDeclaration ].
	^ (aDeclaration first: (aDeclaration findString: 'encoding') - 1) trimRight , (aDeclaration allButFirst: range last + 1)
]

{ #category : 'attributes' }
XLSXXMLScanner >> attributeAt: aSymbol [
	"The value of the attribute with this name and no prefix, or nil."

	1 to: attributeCount do: [ :index |
			((attributeNames at: index) localName == aSymbol and: [ (attributeNames at: index) prefix isNil ]) ifTrue: [
				^ self attributeValueAt: index ] ].
	^ nil
]

{ #category : 'attributes' }
XLSXXMLScanner >> attributeCount [

	^ attributeCount
]

{ #category : 'attributes' }
XLSXXMLScanner >> attributeNameAt: anIndex [

	^ attributeNames at: anIndex
]

{ #category : 'attributes' }
XLSXXMLScanner >> attributeValueAt: anIndex [

	^ self
		  stringFrom: (attributeStarts at: anIndex)
		  to: (attributeStops at: anIndex)
		  isPlain: (attributePlain at: anIndex)
		  isAttribute: true
]

{ #category : 'attributes' }
XLSXXMLScanner >> attributesDo: aBlock [
	"Evaluate the block with the name, the value and four places: those of the attribute and those of its value."

	1 to: attributeCount do: [ :index |
			| attribute |
			attribute := XLSXAttribute new.
			attribute
				setName: (attributeNames at: index)
				value: (self attributeValueAt: index)
				from: base + (attributeStarts at: index) - 1
				to: base + (attributeStops at: index).
			aBlock value: attribute ]
]

{ #category : 'text' }
XLSXXMLScanner >> characterFor: aString [

	| code |
	aString = 'amp' ifTrue: [ ^ $& ].
	aString = 'lt' ifTrue: [ ^ $< ].
	aString = 'gt' ifTrue: [ ^ $> ].
	aString = 'quot' ifTrue: [ ^ $" ].
	aString = 'apos' ifTrue: [ ^ $' ].
	code := (aString beginsWith: '#x')
		        ifTrue: [ self integerFrom: (aString allButFirst: 2) base: 16 ]
		        ifFalse: [ (aString beginsWith: '#') ifTrue: [ self integerFrom: aString allButFirst base: 10 ] ].
	(code isNil or: [ code > 16r10FFFF or: [ code < 32 and: [ (#( 9 10 13 ) includes: code) not ] ] ]) ifTrue: [
		self signalMalformed: ('the entity {1} is not known' format: { aString printString }) ].
	^ Character value: code
]

{ #category : 'scanning' }
XLSXXMLScanner >> checkAttributes [
	"Two attributes with one name are an error of XML. The names are unique objects, so this compares no characters."

	attributeCount > self class maximumAttributes ifTrue: [
		self signalDangerous: ('has an element with more than {1} attributes' format: { self class maximumAttributes }) ].
	2 to: attributeCount do: [ :index |
			| attribute |
			attribute := attributeNames at: index.
			1 to: index - 1 do: [ :other |
					(attributeNames at: other) == attribute ifTrue: [
						self signalMalformed: ('it has the attribute {1} twice' format: { attribute qualifiedName }) ] ] ]
]

{ #category : 'private' }
XLSXXMLScanner >> closeElement [

	name := openNames removeLast.
	openNames isEmpty ifTrue: [ rootIsDone := true ]
]

{ #category : 'attributes' }
XLSXXMLScanner >> columnAttributeAt: aSymbol [
	"The number of the column of an attribute that is the address of a cell, such as BC12. Answer nil when it is absent, and 0 when it is no address. This makes no string, as a large sheet has millions of addresses."

	1 to: attributeCount do: [ :index |
			((attributeNames at: index) localName == aSymbol and: [ (attributeNames at: index) prefix isNil ]) ifTrue: [
				^ self columnFrom: (attributeStarts at: index) to: (attributeStops at: index) ] ].
	^ nil
]

{ #category : 'attributes' }
XLSXXMLScanner >> columnFrom: start to: stop [

	| column place byte |
	column := rowOfAddress := 0.
	place := start.
	[ place <= stop and: [ (byte := bytes at: place) >= 65 ] ] whileTrue: [
			byte := byte bitAnd: 223.
			(byte > 90 or: [ column > 16384 ]) ifTrue: [ ^ 0 ].
			column := column * 26 + byte - 64.
			place := place + 1 ].
	(column > 16384 or: [ place > stop or: [ stop - place > 6 ] ]) ifTrue: [ ^ 0 ].
	place to: stop do: [ :index |
			byte := (bytes at: index) - 48.
			(byte between: 0 and: 9) ifFalse: [ ^ 0 ].
			rowOfAddress := rowOfAddress * 10 + byte ].
	^ column
]

{ #category : 'text' }
XLSXXMLScanner >> decodedFrom: start to: stop [

	| string |
	string := [ (bytes copyFrom: start to: stop) utf8Decoded ]
		          on: ZnCharacterEncodingError
		          do: [ self signalMalformed: 'it has bytes that are not UTF-8' ].
	string do: [ :each |
			(each charCode < 32 and: [ each ~= Character tab and: [ each ~= Character lf and: [ each ~= Character cr ] ] ]) ifTrue: [
				self signalMalformed: 'it has a control character' ] ].
	^ string
]

{ #category : 'accessing' }
XLSXXMLScanner >> depth [
	"The number of elements that are open, with the one that just started."

	^ openNames size
]

{ #category : 'scanning' }
XLSXXMLScanner >> endInput [

	(tokenIndex <= limit or: [ openNames isNotEmpty or: [ rootIsDone not ] ]) ifTrue: [ self signalMalformed: 'it ends too early' ].
	^ kind := nil
]

{ #category : 'private' }
XLSXXMLScanner >> fill [
	"Read more bytes and keep those of the current token. Answer whether there were more."

	| kept count |
	stream ifNil: [ ^ false ].
	tokenIndex := tokenIndex max: 1.
	kept := limit - tokenIndex + 1.
	kept * 2 > bytes size
		ifTrue: [
				bytes := (ByteArray new: bytes size * 2)
					         replaceFrom: 1
					         to: kept
					         with: bytes
					         startingAt: tokenIndex ]
		ifFalse: [
				bytes
					replaceFrom: 1
					to: kept
					with: bytes
					startingAt: tokenIndex ].
	base := base + tokenIndex - 1.
	limit := kept.
	position := 1.
	tokenIndex := 1.
	count := stream readInto: bytes startingAt: kept + 1 count: bytes size - kept.
	limit := kept + count.
	^ count > 0
]

{ #category : 'private' }
XLSXXMLScanner >> growAttributes [

	attributeNames := attributeNames grownBy: attributeNames size.
	attributeStarts := attributeStarts grownBy: attributeStarts size.
	attributeStops := attributeStops grownBy: attributeStops size.
	attributePlain := attributePlain grownBy: attributePlain size
]

{ #category : 'initialization' }
XLSXXMLScanner >> initialize [

	super initialize.
	position := 1.
	limit := base := tokenIndex := attributeCount := 0.
	isEmpty := endIsPending := rootIsDone := false.
	openNames := OrderedCollection new.
	attributeNames := Array new: 16.
	attributeStarts := Array new: 16.
	attributeStops := Array new: 16.
	attributePlain := Array new: 16.
	names := Array new: 256.
	maximumDepth := XLSXLimits new maximumDepth
]

{ #category : 'attributes' }
XLSXXMLScanner >> integerAttributeAt: aSymbol [
	"The value of an attribute that is a number without a sign, or nil when it is absent or something else."

	| value byte |
	1 to: attributeCount do: [ :index |
			((attributeNames at: index) localName == aSymbol and: [ (attributeNames at: index) prefix isNil ]) ifTrue: [
					| start stop |
					start := attributeStarts at: index.
					stop := attributeStops at: index.
					stop < start ifTrue: [ ^ nil ].
					value := 0.
					start to: stop do: [ :each |
							byte := (bytes at: each) - 48.
							(byte between: 0 and: 9) ifFalse: [ ^ nil ].
							value := value * 10 + byte ].
					^ value ] ].
	^ nil
]

{ #category : 'text' }
XLSXXMLScanner >> integerFrom: aString base: anInteger [
	"The number, or nil when the string has something else or is too long for a character."

	(aString size between: 1 and: 10) ifFalse: [ ^ nil ].
	^ aString inject: 0 into: [ :value :each |
			  | digit |
			  digit := each asUppercase digitValue.
			  (digit between: 0 and: anInteger - 1) ifFalse: [ ^ nil ].
			  value * anInteger + digit ]
]

{ #category : 'testing' }
XLSXXMLScanner >> isAtComment [

	^ (bytes at: position + 2) = 45 and: [ (bytes at: position + 3) = 45 ]
]

{ #category : 'testing' }
XLSXXMLScanner >> isEmptyElement [
	"Whether the element that started has no end tag. The scanner gives its end all the same."

	^ isEmpty
]

{ #category : 'accessing' }
XLSXXMLScanner >> kind [

	^ kind
]

{ #category : 'accessing' }
XLSXXMLScanner >> maximumDepth: anInteger [

	maximumDepth := anInteger
]

{ #category : 'accessing' }
XLSXXMLScanner >> name [
	"The name of the element without its prefix, as a symbol."

	^ name localName
]

{ #category : 'private' }
XLSXXMLScanner >> nameFrom: start to: stop hash: anInteger [

	| slot found |
	slot := (anInteger bitAnd: 255) + 1.
	found := names at: slot.
	[ found isNil ] whileFalse: [
			(found matches: bytes from: start to: stop) ifTrue: [ ^ found ].
			found := found next ].
	found := XLSXXMLName on: (bytes copyFrom: start to: stop).
	found next: (names at: slot).
	^ names at: slot put: found
]

{ #category : 'scanning' }
XLSXXMLScanner >> next [
	"Answer the kind of the next token, or nil after the last one."

	endIsPending ifTrue: [
			endIsPending := false.
			tokenIndex := position.
			self closeElement.
			^ kind := #end ].
	[
		tokenIndex := position.
		self scan ] whileFalse: [ self fill ifFalse: [ ^ self endInput ] ].
	^ kind
]

{ #category : 'text' }
XLSXXMLScanner >> nextRichText [
	"The text up to the end of the element that just started, which is a string of a workbook: a text, or several with their own format. What tells how to pronounce the text, the elements rPh, is no part of it."

	| depth result |
	depth := self depth.
	result := nil.
	[ self next == #end and: [ self depth < depth ] ] whileFalse: [
			kind == #start ifTrue: [
					self name == #rPh ifTrue: [ self skipElement ].
					self name == #t ifTrue: [
							| text |
							text := self nextText.
							result := result ifNil: [ text ] ifNotNil: [ result , text ] ] ] ].
	^ result ifNil: [ '' ]
]

{ #category : 'text' }
XLSXXMLScanner >> nextText [
	"The text up to the end of the element that just started, with the text of the elements in it."

	| depth result |
	depth := self depth.
	result := nil.
	[ self next == #end and: [ self depth < depth ] ] whileFalse: [
		kind == #text ifTrue: [ result := result ifNil: [ self text ] ifNotNil: [ result , self text ] ] ].
	^ result ifNil: [ '' ]
]

{ #category : 'text' }
XLSXXMLScanner >> normalizedLines: aString [
	"XML ends each line with a line feed, whatever the file has."

	^ (aString includes: Character cr)
		  ifTrue: [ (aString copyReplaceAll: String crlf with: String lf) copyReplaceAll: String cr with: String lf ]
		  ifFalse: [ aString ]
]

{ #category : 'accessing' }
XLSXXMLScanner >> prefix [

	^ name prefix
]

{ #category : 'accessing' }
XLSXXMLScanner >> rowOfAddress [
	"The row of the address that #columnAttributeAt: read."

	^ rowOfAddress
]

{ #category : 'scanning' }
XLSXXMLScanner >> scan [
	"Read one token from the position. Answer false when the bytes end before it does."

	| next |
	[
		position > limit ifTrue: [ ^ false ].
		(bytes at: position) = 60 ifFalse: [
				openNames isEmpty ifFalse: [ ^ self scanText ].
				self skipOuterSpace.
				tokenIndex := position ].
		position < limit ifFalse: [ ^ false ].
		next := bytes at: position + 1.
		next = 47 ifTrue: [ ^ self scanEndTag ].
		(next = 33 or: [ next = 63 ]) ifFalse: [ ^ self scanStartTag ].
		next = 63
			ifTrue: [ (self skipPast: #[ 63 62 ] from: position + 2) ifFalse: [ ^ false ] ]
			ifFalse: [
					limit - position < 3 ifTrue: [ ^ false ].
					self isAtComment ifFalse: [ ^ self scanDeclaration ].
					(self skipPast: #[ 45 45 62 ] from: position + 4) ifFalse: [ ^ false ] ].
		tokenIndex := position ] repeat
]

{ #category : 'scanning' }
XLSXXMLScanner >> scanAttributeFrom: start [
	"Keep the attribute that starts there, and answer the index after it. Answer 0 when the bytes end first."

	| index quote byte mask plain bytesLimit |
	index := self scanNameFrom: start.
	index = 0 ifTrue: [ ^ 0 ].
	index := self skipSpaceFrom: index.
	index > limit ifTrue: [ ^ 0 ].
	(bytes at: index) = 61 ifFalse: [ self signalBadAttribute ].
	index := self skipSpaceFrom: index + 1.
	index > limit ifTrue: [ ^ 0 ].
	quote := bytes at: index.
	(quote = 34 or: [ quote = 39 ]) ifFalse: [ self signalBadAttribute ].
	attributeCount := attributeCount + 1.
	attributeCount > attributeNames size ifTrue: [ self growAttributes ].
	attributeNames at: attributeCount put: name.
	attributeStarts at: attributeCount put: index + 1.
	mask := 0.
	plain := true.
	bytesLimit := limit.
	[
		index := index + 1.
		index > bytesLimit ifTrue: [ ^ 0 ].
		(byte := bytes at: index) = quote ] whileFalse: [
			mask := mask bitOr: byte.
			(byte = 38 or: [ byte < 32 ])
				ifTrue: [ plain := false ]
				ifFalse: [ byte = 60 ifTrue: [ self signalBadAttribute ] ] ].
	attributeStops at: attributeCount put: index - 1.
	attributePlain at: attributeCount put: (plain and: [ mask < 128 ]).
	^ index + 1
]

{ #category : 'scanning' }
XLSXXMLScanner >> scanCharacterData [

	openNames isEmpty ifTrue: [ self signalMalformed: 'there is text outside the root element' ].
	valueStart := position + 9.
	(self skipPast: #[ 93 93 62 ] from: valueStart) ifFalse: [ ^ false ].
	valueStop := position - 4.
	valueIsPlain := false.
	valueIsRaw := true.
	kind := #text.
	^ true
]

{ #category : 'scanning' }
XLSXXMLScanner >> scanDeclaration [
	"A section of plain characters, or a document type."

	| opening |
	limit - position < 8 ifTrue: [ ^ false ].
	opening := (bytes copyFrom: position to: position + 8) asString.
	opening = '<![CDATA[' ifTrue: [ ^ self scanCharacterData ].
	opening = '<!DOCTYPE' ifTrue: [
		self signalDangerous: 'declares a document type, which may define entities. The library refuses it' ].
	self signalMalformed: 'it has a declaration that is not known'
]

{ #category : 'scanning' }
XLSXXMLScanner >> scanEndTag [

	| index closed |
	index := self scanNameFrom: position + 2.
	index = 0 ifTrue: [ ^ false ].
	closed := name.
	index := self skipSpaceFrom: index.
	index > limit ifTrue: [ ^ false ].
	(bytes at: index) = 62 ifFalse: [ self signalMalformed: 'an end tag is damaged' ].
	(openNames isNotEmpty and: [ openNames last == closed ]) ifFalse: [
		self signalMalformed: ('the end tag {1} closes nothing' format: { closed qualifiedName }) ].
	self closeElement.
	position := index + 1.
	kind := #end.
	^ true
]

{ #category : 'scanning' }
XLSXXMLScanner >> scanNameFrom: start [
	"Keep the name that starts there, and answer the index after it. Answer 0 when the bytes end first."

	| index byte hash |
	index := start.
	hash := 0.
	[
		index > limit ifTrue: [ ^ 0 ].
		byte := bytes at: index.
		byte <= 32 or: [ byte = 62 or: [ byte = 47 or: [ byte = 61 ] ] ] ] whileFalse: [
			hash := hash * 31 + byte bitAnd: 16rFFFFFF.
			index := index + 1 ].
	name := self nameFrom: start to: index - 1 hash: hash.
	^ index
]

{ #category : 'scanning' }
XLSXXMLScanner >> scanStartTag [

	| index element byte |
	attributeCount := 0.
	index := self scanNameFrom: position + 1.
	index = 0 ifTrue: [ ^ false ].
	element := name.
	[
		index := self skipSpaceFrom: index.
		index > limit ifTrue: [ ^ false ].
		byte := bytes at: index.
		byte = 62 or: [ byte = 47 ] ] whileFalse: [
			index := self scanAttributeFrom: index.
			index = 0 ifTrue: [ ^ false ] ].
	isEmpty := byte = 47.
	isEmpty ifTrue: [
			index := index + 1.
			index > limit ifTrue: [ ^ false ].
			(bytes at: index) = 62 ifFalse: [ self signalMalformed: 'a tag is damaged' ] ].
	attributeCount > 1 ifTrue: [ self checkAttributes ].
	rootIsDone ifTrue: [ self signalMalformed: 'it has two root elements' ].
	name := element.
	openNames addLast: element.
	openNames size > maximumDepth ifTrue: [
		self signalDangerous: ('nests more than {1} elements' format: { maximumDepth }) ].
	endIsPending := isEmpty.
	position := index + 1.
	kind := #start.
	^ true
]

{ #category : 'scanning' }
XLSXXMLScanner >> scanText [

	| index byte mask plain bytesLimit |
	index := position.
	mask := 0.
	plain := true.
	bytesLimit := limit.
	[ index <= bytesLimit and: [ (byte := bytes at: index) ~= 60 ] ] whileTrue: [
			mask := mask bitOr: byte.
			byte < 39 ifTrue: [ (byte = 38 or: [ byte < 32 and: [ byte ~= 10 and: [ byte ~= 9 ] ] ]) ifTrue: [ plain := false ] ].
			index := index + 1 ].
	index > bytesLimit ifTrue: [ ^ false ].
	valueStart := position.
	valueStop := index - 1.
	valueIsPlain := plain and: [ mask < 128 ].
	valueIsRaw := false.
	position := index.
	kind := #text.
	^ true
]

{ #category : 'initialization' }
XLSXXMLScanner >> setBytes: aByteArray [

	bytes := aByteArray.
	limit := bytes size.
	self skipByteOrderMark
]

{ #category : 'initialization' }
XLSXXMLScanner >> setStream: aMemberStream [

	stream := aMemberStream.
	bytes := ByteArray new: 65536.
	self fill.
	self skipByteOrderMark
]

{ #category : 'signalling' }
XLSXXMLScanner >> signalBadAttribute [

	self signalMalformed: ('the value of the attribute {1} is damaged' format: { name qualifiedName })
]

{ #category : 'signalling' }
XLSXXMLScanner >> signalDangerous: aString [

	XLSXDangerousFileError signal: ('{1} {2}.' format: {
				 self sourceName.
				 aString })
]

{ #category : 'signalling' }
XLSXXMLScanner >> signalMalformed: aString [

	XLSXFormatError signal: ('{1} is not well formed at byte {2}: {3}.' format: {
				 self sourceName.
				 self start.
				 aString })
]

{ #category : 'initialization' }
XLSXXMLScanner >> skipByteOrderMark [

	(limit >= 3 and: [ (bytes at: 1) = 16rEF and: [ (bytes at: 2) = 16rBB and: [ (bytes at: 3) = 16rBF ] ] ]) ifTrue: [
		position := 4 ]
]

{ #category : 'scanning' }
XLSXXMLScanner >> skipElement [
	"Go to the end of the element that just started."

	| depth |
	depth := self depth.
	[ self next == #end and: [ self depth < depth ] ] whileFalse
]

{ #category : 'scanning' }
XLSXXMLScanner >> skipOuterSpace [
	"Outside the root element, only spaces are allowed."

	| byte |
	[ position <= limit and: [ (byte := bytes at: position) ~= 60 ] ] whileTrue: [
			byte > 32 ifTrue: [ self signalMalformed: 'there is text outside the root element' ].
			position := position + 1 ]
]

{ #category : 'scanning' }
XLSXXMLScanner >> skipPast: aByteArray from: anIndex [
	"Move after the next bytes equal to my argument, which end with a different byte than they start."

	| last size |
	last := aByteArray last.
	size := aByteArray size.
	anIndex + size - 1 to: limit do: [ :index |
			((bytes at: index) = last and: [
				 (1 to: size - 1) allSatisfy: [ :each | (bytes at: index - size + each) = (aByteArray at: each) ] ]) ifTrue: [
					position := index + 1.
					^ true ] ].
	^ false
]

{ #category : 'scanning' }
XLSXXMLScanner >> skipSpaceFrom: anIndex [

	| index |
	index := anIndex.
	[ index <= limit and: [ (bytes at: index) <= 32 ] ] whileTrue: [ index := index + 1 ].
	^ index
]

{ #category : 'accessing' }
XLSXXMLScanner >> source: aString [
	"What I read, such as the name of a part. My errors say it."

	source := aString
]

{ #category : 'signalling' }
XLSXXMLScanner >> sourceName [

	^ source ifNil: [ 'The XML' ] ifNotNil: [ 'The XML of {1}' format: { source } ]
]

{ #category : 'accessing' }
XLSXXMLScanner >> start [
	"The place of the first byte of the token, counted from 0."

	^ base + tokenIndex - 1
]

{ #category : 'accessing' }
XLSXXMLScanner >> stop [
	"The place after the last byte of the token."

	^ base + position - 1
]

{ #category : 'text' }
XLSXXMLScanner >> stringFrom: start to: stop isPlain: isPlain isAttribute: isAttribute [

	| string |
	stop < start ifTrue: [ ^ '' ].
	isPlain ifTrue: [
			^ (ByteString new: stop - start + 1)
				  replaceFrom: 1
				  to: stop - start + 1
				  with: bytes
				  startingAt: start ].
	string := self normalizedLines: (self decodedFrom: start to: stop).
	isAttribute ifTrue: [
			string := string collect: [ :each |
					          each charCode < 32
						          ifTrue: [ Character space ]
						          ifFalse: [ each ] ] ].
	^ (string includes: $&)
		  ifTrue: [ self withEntities: string ]
		  ifFalse: [ string ]
]

{ #category : 'text' }
XLSXXMLScanner >> text [
	"The characters of a text token."

	^ valueIsRaw
		  ifTrue: [ self normalizedLines: (self decodedFrom: valueStart to: valueStop) ]
		  ifFalse: [
				  self
					  stringFrom: valueStart
					  to: valueStop
					  isPlain: valueIsPlain
					  isAttribute: false ]
]

{ #category : 'text' }
XLSXXMLScanner >> withEntities: aString [

	| source |
	source := aString readStream.
	^ String streamContents: [ :out |
			  [ source atEnd ] whileFalse: [
					  | next |
					  next := source next.
					  out nextPut: (next = $&
							   ifTrue: [ self characterFor: (source upTo: $;) ]
							   ifFalse: [ next ]) ] ]
]

{ #category : 'accessing' }
XLSXXMLScanner >> xmlName [

	^ name
]
