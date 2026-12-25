"
I test the scanner of XML. For example, #testReadsAByteAtATime gives it a stream that answers one byte for each read.
"
Class {
	#name : 'XLSXXMLScannerTest',
	#superclass : 'TestCase',
	#category : 'XLSX-Tests-XML',
	#package : 'XLSX-Tests',
	#tag : 'XML'
}

{ #category : 'helpers' }
XLSXXMLScannerTest >> accented [
	"A letter that takes two bytes in UTF-8."

	^ String with: (Character value: 233)
]

{ #category : 'tests' }
XLSXXMLScannerTest >> testAttributes [

	| scanner |
	scanner := XLSXXMLScanner on: '<a r:id="one" id=''two"'' n = "42" bad="4x"/>' utf8Encoded.
	scanner next.
	self assert: (scanner attributeAt: #id) equals: 'two"'.
	self assert: (scanner integerAttributeAt: #n) equals: 42.
	self assert: (scanner integerAttributeAt: #bad) isNil.
	self assert: (scanner attributeAt: #absent) isNil
]

{ #category : 'tests' }
XLSXXMLScannerTest >> testEntities [

	self assert: (self tokens: '<a>&lt;&amp;&gt;&quot;&apos;</a>') second equals: '<&>"'''.
	self assert: (self tokens: '<a>&#233;</a>') second equals: self accented.
	self assert: (self tokens: '<a>&#x1F600;</a>') second equals: (String with: (Character value: 16r1F600)).
	self assert: (self tokens: '<a><![CDATA[<b>&amp;]]></a>') second equals: '<b>&amp;'
]

{ #category : 'tests' }
XLSXXMLScannerTest >> testLineEndsAreNormalized [

	| source |
	source := '<a>{1}b{2}</a>' format: {
			          String crlf.
			          String cr }.
	self assert: (self tokens: source) second equals: ('{1}b{1}' format: { String lf })
]

{ #category : 'tests' }
XLSXXMLScannerTest >> testPlacesAreThoseOfTheBytes [

	| scanner source |
	source := ('<a>{1}<b c="d"/></a>' format: { self accented }) utf8Encoded.
	scanner := XLSXXMLScanner onStream: (XLSXSlowStream on: source).
	[ scanner next = #start and: [ scanner name = #b ] ] whileFalse.
	self assert: (source copyFrom: scanner start + 1 to: scanner stop) asString equals: '<b c="d"/>'
]

{ #category : 'tests' }
XLSXXMLScannerTest >> testReadsAByteAtATime [

	| source |
	source := ('<?xml version="1.0"?><a b="1"><!-- c --><d>{1}&amp;<![CDATA[x]]></d></a >' format: { self accented }) utf8Encoded.
	self
		assert: (self tokensOf: (XLSXXMLScanner onStream: (XLSXSlowStream on: source)))
		equals: (self tokensOf: (XLSXXMLScanner on: source))
]

{ #category : 'tests' }
XLSXXMLScannerTest >> testReadsManyAttributes [

	| scanner |
	scanner := XLSXXMLScanner on: (String streamContents: [ :stream |
				            stream << '<a'.
				            1 to: 40 do: [ :each | stream << (' n{1}="{1}"' format: { each }) ].
				            stream << '/>' ]) utf8Encoded.
	scanner next.
	self assert: (scanner integerAttributeAt: #n40) equals: 40
]

{ #category : 'tests' }
XLSXXMLScannerTest >> testRefusesADeepDocument [

	| source |
	source := String streamContents: [ :stream | 300 timesRepeat: [ stream << '<a>' ] ].
	self should: [ self tokens: source ] raise: XLSXDangerousFileError
]

{ #category : 'tests' }
XLSXXMLScannerTest >> testRefusesADocumentType [

	self should: [ self tokens: '<!DOCTYPE a [<!ENTITY b "c">]><a>&b;</a>' ] raise: XLSXDangerousFileError
]

{ #category : 'tests' }
XLSXXMLScannerTest >> testRefusesWhatIsNotWellFormed [

	#( '' 'text' '<a>' '<a></b>' '<a/><b/>' '<a b=1/>' '<a b="1" b="2"/>' '<a>&unknown;</a>' '<a>&#0;</a>' '<a b="<"/>' '<a/>text'
	   '<a><!-- </a>' '<a><![CDATA[</a>' '<1/>' ) do: [ :source | self should: [ self tokens: source ] raise: XLSXFormatError ]
]

{ #category : 'tests' }
XLSXXMLScannerTest >> testTokens [

	self assert: (self tokens: '<?xml version="1.0"?><x:a xmlns:x="n"><b/>one<!-- two --> three</x:a>') equals: {
			(#start -> #a).
			(#start -> #b).
			(#end -> #b).
			'one'.
			' three'.
			(#end -> #a) }
]

{ #category : 'helpers' }
XLSXXMLScannerTest >> tokens: aString [

	^ self tokensOf: (XLSXXMLScanner on: aString utf8Encoded)
]

{ #category : 'helpers' }
XLSXXMLScannerTest >> tokensOf: aScanner [

	| tokens |
	tokens := OrderedCollection new.
	[ aScanner next isNil ] whileFalse: [
			tokens add: (aScanner kind = #text
					 ifTrue: [ aScanner text ]
					 ifFalse: [ aScanner kind -> aScanner name ]) ].
	^ tokens asArray
]
