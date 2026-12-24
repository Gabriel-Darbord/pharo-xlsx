"
I am a part of what a sheet says beside its rows, such as its columns or its links. My subclasses read it and change it in the XML of the sheet, and leave the rest as it is.
"
Class {
	#name : 'XLSXSheetPart',
	#superclass : 'Object',
	#instVars : [
		'sheet'
	],
	#category : 'XLSX-Layout',
	#package : 'XLSX',
	#tag : 'Layout'
}

{ #category : 'instance creation' }
XLSXSheetPart class >> of: aSheet [

	^ self new setSheet: aSheet
]

{ #category : 'private' }
XLSXSheetPart >> add: aString toList: aSymbol [
	"Add the element to a list of the sheet, which I create when there is none. Many lists say how many elements they have."

	| list |
	list := self frame root elementNamed: aSymbol.
	list ifNil: [
			^ sheet
				  addToFrame: ('<{1} count="1">{2}</{1}>' format: {
							   (self prefixed: aSymbol).
							   aString })
				  named: aSymbol ].
	self frame
		setAttribute: #count of: list to: list elements size + 1;
		add: aString to: list
]

{ #category : 'private' }
XLSXSheetPart >> change: aBlock [
	"Evaluate the block, which edits the XML of the sheet."

	sheet
		checkIsWorksheet;
		beChanged.
	self frame edit: aBlock
]

{ #category : 'private' }
XLSXSheetPart >> frame [

	^ sheet frame
]

{ #category : 'private' }
XLSXSheetPart >> prefixed: aString [

	^ self frame prefixed: aString
]

{ #category : 'private' }
XLSXSheetPart >> remove: anElement fromList: aSymbol [
	"The format has no empty lists."

	| list |
	list := self frame root elementNamed: aSymbol.
	list elements size = 1 ifTrue: [ ^ self frame removeElement: list ].
	(list attributeAt: #count) ifNotNil: [ self frame setAttribute: #count of: list to: list elements size - 1 ].
	self frame removeElement: anElement
]

{ #category : 'initialization' }
XLSXSheetPart >> setSheet: aSheet [

	sheet := aSheet
]
