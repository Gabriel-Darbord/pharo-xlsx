"
I merge cells of a sheet, so that they look like one.

	(XLSXMerger of: sheet) merge: (XLSXArea from: 'A1:C1')
"
Class {
	#name : 'XLSXMerger',
	#superclass : 'XLSXSheetPart',
	#category : 'XLSX-Layout',
	#package : 'XLSX',
	#tag : 'Layout'
}

{ #category : 'private' }
XLSXMerger >> checkArea: anArea [
	"Excel shows only the first cell, so a value in another one would be lost to the reader."

	anArea isOneCell ifTrue: [ self refuse: anArea because: 'this is one cell' ].
	sheet mergedAreas
		detect: [ :each | each intersects: anArea ]
		ifFound: [ :each | self refuse: anArea because: ('{1} is merged already' format: { each }) ].
	sheet tables
		detect: [ :each | each area intersects: anArea ]
		ifFound: [ :each | self refuse: anArea because: ('the table {1} cannot have merged cells' format: { each name printString }) ].
	sheet rowSource ifNotNil: [ ^ self ].
	sheet cellsIn: anArea do: [ :each |
			(each isEmpty or: [ each reference = anArea first ]) ifFalse: [
				self refuse: anArea because: ('{1} has a value, which would not be shown' format: { each reference }) ] ]
]

{ #category : 'editing' }
XLSXMerger >> merge: anArea [

	sheet checkIsWorksheet.
	self checkArea: anArea.
	self change: [
			self
				add: ('<{1} ref="{2}"/>' format: {
							 (self prefixed: 'mergeCell').
							 anArea })
				toList: #mergeCells ].
	sheet areaMerged: anArea
]

{ #category : 'private' }
XLSXMerger >> refuse: anArea because: aReason [

	XLSXEditError signal: ('The cells {1} were not merged: {2}.' format: {
				 anArea.
				 aReason })
]
