"
I test the edits of an XML document that keep all the other bytes. For example, #testReplacesTextOnly changes the text of one element.
"
Class {
	#name : 'XLSXDocumentTest',
	#superclass : 'TestCase',
	#category : 'XLSX-Tests-XML',
	#package : 'XLSX-Tests',
	#tag : 'XML'
}

{ #category : 'helpers' }
XLSXDocumentTest >> assert: aDocument isWritten: aString [

	self assert: aDocument bytes utf8Decoded equals: aString
]

{ #category : 'helpers' }
XLSXDocumentTest >> document: aString [

	^ XLSXDocument on: aString utf8Encoded
]

{ #category : 'tests' }
XLSXDocumentTest >> testAddsElements [

	| document |
	document := self document: '<x:a><x:b/><x:d/></x:a>'.
	document add: '<x:c/>' to: document root before: #( d e ).
	document add: '<x:f/>' to: document root.
	document add: 'text' to: (document root elementNamed: #b).
	self assert: document isWritten: '<x:a><x:b>text</x:b><x:c/><x:d/><x:f/></x:a>'.
	self assert: (document prefixed: 'g') equals: 'x:g'
]

{ #category : 'tests' }
XLSXDocumentTest >> testAttributes [

	| document accented |
	accented := String with: (Character value: 233).
	document := self document: '<a x=''1'' y = "2" z="3"/>'.
	document setAttribute: #x of: document root to: 'it''s'.
	document removeAttribute: #y of: document root.
	document setAttribute: #w of: document root to: '"' , accented.
	self assert: document isWritten: ('<a w="&quot;{1}" x=''it&#39;s'' z="3"/>' format: { accented })
]

{ #category : 'tests' }
XLSXDocumentTest >> testManyEditsAtOnce [

	| document |
	document := self document: '<a><b/><b/><b/></a>'.
	document edit: [
			document setAttribute: #n of: document root elements first to: 1.
			document removeElement: document root elements second.
			document setAttribute: #n of: document root elements third to: 3.
			document insert: '<c/>' at: document root contentStart ].
	self assert: document isWritten: '<a><c/><b n="1"/><b n="3"/></a>'
]

{ #category : 'tests' }
XLSXDocumentTest >> testReadsATree [

	| root |
	root := (self document: '<a><b n="1" on="true"/><c>text</c><b n="x"/></a>') root.
	self assert: (root elementsNamed: #b) size equals: 2.
	self assert: (root elementNamed: #c) text equals: 'text'.
	self assert: ((root elementNamed: #b) integerAt: #n) equals: 1.
	self assert: ((root elementNamed: #b) booleanAt: #on).
	self assert: (root elements last integerAt: #n) isNil.
	self assert: (root elementNamed: #d) isNil
]

{ #category : 'tests' }
XLSXDocumentTest >> testRemovesAndReplaces [

	| document |
	document := self document: '<a><b/> <c>x</c></a>'.
	self assert: (document sourceOf: (document root elementNamed: #c)) equals: '<c>x</c>'.
	document replaceElement: (document root elementNamed: #c) with: '<d/>'.
	document removeElement: (document root elementNamed: #b).
	self assert: document isWritten: '<a> <d/></a>'
]

{ #category : 'tests' }
XLSXDocumentTest >> testReplacesTextOnly [

	| document |
	document := self document: '<a  x=''1'' ><b>old</b ><!-- kept --></a>'.
	document setText: '<new>' of: (document root elementNamed: #b).
	self assert: document isWritten: '<a  x=''1'' ><b>&lt;new&gt;</b ><!-- kept --></a>'
]
