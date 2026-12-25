"
I know the links of the cells of a sheet. A link goes to an address of the web, or to a place of the workbook after a number sign.

	(XLSXLinks of: sheet) at: (XLSXReference from: 'A1') put: '#Sheet2!A1'
"
Class {
	#name : 'XLSXLinks',
	#superclass : 'XLSXSheetPart',
	#category : 'XLSX-Layout',
	#package : 'XLSX',
	#tag : 'Layout'
}

{ #category : 'private' }
XLSXLinks >> add: aString at: aReference [
	"A place of the workbook is written in the sheet. Another address is a relationship of the sheet."

	| target |
	target := aString first = $#
		          ifTrue: [ 'location="{1}"' format: { (XLSXXMLWriter escapedAttribute: aString allButFirst) } ]
		          ifFalse: [
				          'r:id="{1}" xmlns:r="{2}"' format: {
						          (sheet part relationships addType: 'hyperlink' externalTarget: aString).
						          sheet workbook relationshipNamespace } ].
	self change: [
			self addLink: ('<{1} ref="{2}" {3}/>' format: {
						 (self prefixed: 'hyperlink').
						 aReference.
						 target }) ]
]

{ #category : 'private' }
XLSXLinks >> addLink: aString [
	"This list has no count, unlike the others."

	(self frame root elementNamed: #hyperlinks)
		ifNil: [
				sheet
					addToFrame: ('<{1}>{2}</{1}>' format: {
								 (self prefixed: 'hyperlinks').
								 aString })
					named: #hyperlinks ]
		ifNotNil: [ :list | self frame add: aString to: list ]
]

{ #category : 'private' }
XLSXLinks >> areaOf: anElement [

	^ XLSXArea from: (anElement attributeAt: #ref ifAbsent: [ '' ]) ifInvalid: [ nil ]
]

{ #category : 'accessing' }
XLSXLinks >> at: aReference [
	"Where the link of the cell goes, or nil when it has none."

	| element relationship place |
	element := (self elementAt: aReference) ifNil: [ ^ nil ].
	relationship := (element prefixedAttributeAt: #id) ifNotNil: [ :id | sheet part relationships at: id ].
	place := element attributeAt: #location.
	^ (relationship ifNil: [ '' ] ifNotNil: [ relationship target ]) , (place ifNil: [ '' ] ifNotNil: [ '#' , place ])
]

{ #category : 'accessing' }
XLSXLinks >> at: aReference put: aString [

	| old |
	sheet checkIsWorksheet.
	aString ifNotNil: [ self checkTarget: aString ].
	old := self elementAt: aReference.
	(old isNotNil and: [ (self areaOf: old) isOneCell not ]) ifTrue: [
			XLSXEditError signal: ('{1} shares its link with the cells {2}.' format: {
						 aReference.
						 (self areaOf: old) }) ].
	old ifNotNil: [ self remove: old ].
	aString ifNotNil: [ self add: aString at: aReference ]
]

{ #category : 'private' }
XLSXLinks >> checkTarget: aString [
	"Excel repairs a file with a link that is no address."

	(aString isEmpty or: [ aString = '#' ]) ifTrue: [ XLSXValueError signal: 'A link cannot be empty.' ].
	aString size > 2079 ifTrue: [ XLSXValueError signal: 'A link has at most 2079 characters.' ].
	aString first = $# ifTrue: [ ^ self ].
	aString detect: [ :each | each charCode <= 32 or: [ '<>"{}|\^`' includes: each ] ] ifFound: [ :each |
			XLSXValueError signal:
				('The link {1} is no address, because it has the character {2}. Write such a character as %{3}.' format: {
						 (aString truncateWithElipsisTo: 80) printString.
						 each printString.
						 (each charCode printPaddedWith: $0 to: 2 base: 16) }) ]
]

{ #category : 'private' }
XLSXLinks >> elementAt: aReference [

	^ self elements
		  detect: [ :each |
				  | area |
				  area := self areaOf: each.
				  area isNotNil and: [ area includesRow: aReference row column: aReference column ] ]
		  ifNone: [ nil ]
]

{ #category : 'accessing' }
XLSXLinks >> elements [

	^ self frame root elementsAt: #hyperlinks named: #hyperlink
]

{ #category : 'private' }
XLSXLinks >> remove: anElement [
	"The relationship goes too, unless another link has the same one."

	| id shared |
	id := anElement prefixedAttributeAt: #id.
	shared := (self elements count: [ :each | (each prefixedAttributeAt: #id) = id ]) > 1.
	self change: [ self remove: anElement fromList: #hyperlinks ].
	(id isNil or: [ shared ]) ifTrue: [ ^ self ].
	(sheet part relationships at: id) ifNotNil: [ :relationship | sheet part relationships remove: relationship ]
]
