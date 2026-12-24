"
I am the styles of a workbook. A cell gives the place of its style, from 0.

	workbook styles at: cell styleIndex
"
Class {
	#name : 'XLSXStyles',
	#superclass : 'Object',
	#instVars : [
		'part',
		'cellFormats',
		'numberFormats',
		'styles',
		'workbookPart',
		'indexes'
	],
	#category : 'XLSX-Styles',
	#package : 'XLSX',
	#tag : 'Styles'
}

{ #category : 'accessing' }
XLSXStyles class >> newContentsIn: aNamespace [
	"The styles of a new workbook. Excel wants the two first fills to be these ones."

	^ '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<styleSheet xmlns="{1}"><fonts count="1"><font><sz val="11"/><name val="Calibri"/><family val="2"/></font></fonts><fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills><borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders><cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs><cellXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/></cellXfs><cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>'
		  format: { aNamespace }
]

{ #category : 'instance creation' }
XLSXStyles class >> of: aWorkbookPart [
	"The workbook may have no part for its styles: then all cells have the first style, which is the usual one."

	^ self new setWorkbookPart: aWorkbookPart
]

{ #category : 'private' }
XLSXStyles >> add: aString to: aList [
	"Add the XML at the end of the list, and answer its place from 0."

	| list count |
	self createList: aList.
	list := self document root elementNamed: aList.
	count := list elements size.
	count >= self maximumSize ifTrue: [
		XLSXEditError signal: ('A workbook has at most {1} different styles.' format: { self maximumSize }) ].
	self document edit: [
			self document
				setAttribute: #count of: list to: count + 1;
				add: aString to: list ].
	self forgetTree.
	^ count
]

{ #category : 'accessing' }
XLSXStyles >> at: anIndex [
	"The style that a cell names with this index, from 0. An index that the file does not define gives the usual style, as in Excel."

	| position |
	position := anIndex + 1.
	(position > self cellFormats size and: [ position > 1 ]) ifTrue: [ ^ self at: 0 ].
	[ styles size < position ] whileTrue: [ styles add: nil ].
	^ (styles at: position) ifNil: [
		  styles
			  at: position
			  put: (XLSXStyle new setStyles: self index: anIndex element: (self cellFormats at: position ifAbsent: [ nil ])) ]
]

{ #category : 'private' }
XLSXStyles >> cellFormats [

	^ cellFormats ifNil: [ cellFormats := part ifNil: [ #(  ) ] ifNotNil: [ self document root elementsAt: #cellXfs named: #xf ] ]
]

{ #category : 'private' }
XLSXStyles >> createList: aList [

	| document order |
	document := self document.
	(document root elementNamed: aList) ifNotNil: [ ^ self ].
	order := #( numFmts fonts fills borders cellStyleXfs cellXfs cellStyles dxfs tableStyles colors extLst ).
	document
		replace: aList
		in: document root
		with: (self emptyElement: aList attributes: '')
		order: order
]

{ #category : 'private' }
XLSXStyles >> createPart [
	"A workbook without styles gets the ones that Excel gives to a new workbook. Some programs look for the usual name of the part."

	| name |
	part ifNotNil: [ ^ self ].
	name := workbookPart folder , 'styles.xml'.
	(workbookPart package partNamed: name) ifNotNil: [ name := workbookPart package unusedNameLike: workbookPart folder , 'styles{1}.xml' ].
	part := workbookPart package
		        addPartNamed: name
		        contentType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml'
		        contents: (self class newContentsIn: workbookPart document root namespace) utf8Encoded.
	workbookPart relationships addType: 'styles' target: (name allButFirst: workbookPart folder size).
	self forgetTree
]

{ #category : 'accessing' }
XLSXStyles >> document [

	^ part document
]

{ #category : 'accessing' }
XLSXStyles >> emptyElement: aString attributes: anotherString [

	^ '<{1}{2}/>' format: {
			  (self prefixed: aString).
			  anotherString }
]

{ #category : 'private' }
XLSXStyles >> forgetTree [
	"The elements of the old tree have the old places."

	cellFormats := nil
]

{ #category : 'editing' }
XLSXStyles >> indexOf: aStyle [
	"The index that a cell has to name. The style goes in the file now when it is new."

	aStyle styles == self ifFalse: [
		XLSXEditError signal: 'The style belongs to another workbook. Make the same one from a style of this workbook.' ].
	aStyle index ifNil: [ aStyle index: (self indexOfSource: (self sourceFor: aStyle) in: #cellXfs named: #xf) ].
	^ aStyle index
]

{ #category : 'private' }
XLSXStyles >> indexOfSource: aString in: aList named: aName [
	"The place of the XML in the list, from 0. It is added when the list does not have the same."

	| known |
	known := indexes at: aList ifAbsentPut: [ self indexesOf: aList named: aName ].
	^ known at: aString ifAbsent: [
			  | index |
			  index := self add: aString to: aList.
			  known at: aString put: index.
			  index ]
]

{ #category : 'private' }
XLSXStyles >> indexesOf: aList named: aName [

	| known |
	known := Dictionary new.
	(self document root elementsAt: aList named: aName) withIndexDo: [ :each :index |
		known at: (self document sourceOf: each) ifAbsentPut: [ index - 1 ] ].
	^ known
]

{ #category : 'accessing' }
XLSXStyles >> maximumSize [
	"The most styles that Excel opens in one workbook."

	^ 65490
]

{ #category : 'accessing' }
XLSXStyles >> numberFormatAt: anInteger [
	"The format with this number. A number without a definition gives the general format."

	^ self numberFormats
		  at: anInteger
		  ifAbsentPut: [ XLSXNumberFormat code: ((XLSXNumberFormat builtInCodeAt: anInteger) ifNil: [ 'General' ]) ]
]

{ #category : 'private' }
XLSXStyles >> numberFormats [

	numberFormats ifNotNil: [ ^ numberFormats ].
	numberFormats := Dictionary new.
	part ifNotNil: [
			(self document root elementsAt: #numFmts named: #numFmt) do: [ :each |
					numberFormats
						at: (each integerAt: #numFmtId)
						put: (XLSXNumberFormat code: (each attributeAt: #formatCode ifAbsent: [ 'General' ])) ] ].
	^ numberFormats
]

{ #category : 'private' }
XLSXStyles >> numberOfFormat: aString [
	"The number that the file gives to the code of a format. The numbers under 164 are the ones that Excel gives."

	| number |
	self numberFormats keysAndValuesDo: [ :key :format | format code = aString ifTrue: [ ^ key ] ].
	number := #( 0 1 2 3 4 9 10 11 12 13 15 16 17 18 19 20 21 45 46 47 48 49 )
		          detect: [ :each |
		          (XLSXNumberFormat builtInCodeAt: each) = aString and: [ (self numberFormats includesKey: each) not ] ]
		          ifNone: [ nil ].
	number ifNotNil: [ ^ number ].
	number := (self numberFormats keys inject: 163 into: [ :max :each | max max: each ]) + 1.
	self
		add: (self emptyElement: 'numFmt' attributes: (' numFmtId="{1}" formatCode="{2}"' format: {
						  number.
						  (XLSXXMLWriter escapedAttribute: aString) }))
		to: #numFmts.
	self numberFormats at: number put: (XLSXNumberFormat code: aString).
	^ number
]

{ #category : 'accessing' }
XLSXStyles >> part [
	^ part
]

{ #category : 'accessing' }
XLSXStyles >> prefixed: aString [
	"The name of an element as the part writes it. The usual part has no prefix."

	^ part ifNil: [ aString ] ifNotNil: [ self document prefixed: aString ]
]

{ #category : 'initialization' }
XLSXStyles >> reset [

	cellFormats := nil.
	numberFormats := nil.
	indexes := Dictionary new.
	styles := OrderedCollection new
]

{ #category : 'initialization' }
XLSXStyles >> setWorkbookPart: aPart [

	workbookPart := aPart.
	part := aPart relationships partOfType: 'styles'.
	self reset
]

{ #category : 'accessing' }
XLSXStyles >> size [

	^ self cellFormats size
]

{ #category : 'accessing' }
XLSXStyles >> sourceAt: anIndex in: aList named: aName [
	"The XML of an element of a list, from 0. A place that the file does not define gives an empty element."

	| elements |
	self createPart.
	elements := self document root elementsAt: aList named: aName.
	^ anIndex < elements size
		  ifTrue: [ self document sourceOf: (elements at: anIndex + 1) ]
		  ifFalse: [ self emptyElement: aName attributes: '' ]
]

{ #category : 'private' }
XLSXStyles >> sourceFor: aStyle [
	"The XML of the style. What it does not change is as in the style that it comes from."

	| document root |
	self createPart.
	document := XLSXDocument on: (self sourceAt: aStyle baseIndex in: #cellXfs named: #xf) utf8Encoded.
	root := document root.
	document edit: [
			aStyle sources at: #numberFormat ifPresent: [ :code |
					document setAttribute: #numFmtId of: root to: (self numberOfFormat: code).
					document setAttribute: #applyNumberFormat of: root to: 1 ].
			#( #( font fonts fontId applyFont ) #( fill fills fillId applyFill ) #( border borders borderId applyBorder ) ) do: [ :each |
					aStyle sources at: each first ifPresent: [ :source |
							document setAttribute: each third of: root to: (self indexOfSource: source in: each second named: each first).
							document setAttribute: each fourth of: root to: 1 ] ].
			aStyle sources at: #alignment ifPresent: [ :source |
					document setAttribute: #applyAlignment of: root to: 1.
					document
						replace: #alignment
						in: root
						with: source
						order: #( alignment protection extLst ) ] ].
	^ document bytes utf8Decoded
]

{ #category : 'accessing' }
XLSXStyles >> sourceOfAlignment: anElement [
	"The places in an old element may be wrong after an edit, but not its attributes."

	| alignment |
	alignment := anElement ifNotNil: [ anElement elementNamed: #alignment ].
	^ self emptyElement: 'alignment' attributes: (String streamContents: [ :stream |
				   alignment ifNotNil: [
						   alignment attributes do: [ :each |
								   stream nextPutAll: (' {1}="{2}"' format: {
											    each localName.
											    (XLSXXMLWriter escapedAttribute: each value) }) ] ] ])
]
