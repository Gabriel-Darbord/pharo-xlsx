"
I am the filter of a sheet: buttons in its first row that hide the rows below.

	(XLSXFilter of: sheet) area: (XLSXArea from: 'A1:C9')
"
Class {
	#name : 'XLSXFilter',
	#superclass : 'XLSXSheetPart',
	#category : 'XLSX-Layout',
	#package : 'XLSX',
	#tag : 'Layout'
}

{ #category : 'accessing' }
XLSXFilter >> area [

	^ self element ifNotNil: [ :element | XLSXArea from: (element attributeAt: #ref ifAbsent: [ '' ]) ifInvalid: [ nil ] ]
]

{ #category : 'accessing' }
XLSXFilter >> area: anArea [
	"A filter that hides rows now is not changed, because only Excel knows which rows would come back."

	| element |
	sheet checkIsWorksheet.
	element := self element.
	(element isNotNil and: [ element elements isNotEmpty ]) ifTrue: [
			XLSXEditError signal:
				('The filter of the sheet {1} hides rows. This library does not change it.' format: { sheet name printString }) ].
	anArea ifNotNil: [ self checkArea: anArea ].
	self change: [
			element ifNotNil: [ self frame removeElement: element ].
			anArea ifNotNil: [
					sheet
						addToFrame: ('<{1} ref="{2}"/>' format: {
									 (self prefixed: 'autoFilter').
									 anArea })
						named: #autoFilter ] ].
	self nameArea: anArea
]

{ #category : 'private' }
XLSXFilter >> checkArea: anArea [

	sheet tables select: [ :each | each area intersects: anArea ] thenDo: [ :each |
			XLSXEditError signal: ('The filter {1} would cross the table {2}, which has its own filter.' format: {
						 anArea.
						 each name printString }) ]
]

{ #category : 'accessing' }
XLSXFilter >> element [

	^ self frame root elementNamed: #autoFilter
]

{ #category : 'private' }
XLSXFilter >> nameArea: anArea [
	"Excel gives the area of a filter a hidden name, which belongs to the sheet."

	sheet workbook setName: '_xlnm._FilterDatabase' of: sheet to: (anArea ifNotNil: [
				 '''{1}''!{2}' format: {
						 (sheet name copyReplaceAll: '''' with: '''''').
						 anArea asAbsoluteString } ])
]
