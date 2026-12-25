"
I know the rows and the columns of a sheet that stay on the screen when the user moves.

	(XLSXPanes of: sheet) freezeRows: 1 columns: 0
"
Class {
	#name : 'XLSXPanes',
	#superclass : 'XLSXSheetPart',
	#category : 'XLSX-Layout',
	#package : 'XLSX',
	#tag : 'Layout'
}

{ #category : 'private' }
XLSXPanes >> addView: aString [

	sheet workbook ensureView.
	sheet
		addToFrame: ('<{1}><{2} workbookViewId="0">{3}</{2}></{1}>' format: {
					 (self prefixed: 'sheetViews').
					 (self prefixed: 'sheetView').
					 aString })
		named: #sheetViews
]

{ #category : 'accessing' }
XLSXPanes >> columns [

	^ self frameOf: #xSplit
]

{ #category : 'accessing' }
XLSXPanes >> frameOf: aSymbol [
	"The number of rows or columns that stay. A pane that the user only divided counts in points, and does not stay."

	| pane |
	pane := self views isEmpty ifFalse: [ self views first elementNamed: #pane ].
	^ (pane isNotNil and: [ #( 'frozen' 'frozenSplit' ) includes: (pane attributeAt: #state ifAbsent: [ 'split' ]) ])
		  ifTrue: [ (XLSXNumberParser numberFrom: (pane attributeAt: aSymbol ifAbsent: [ '0' ])) truncated ]
		  ifFalse: [ 0 ]
]

{ #category : 'editing' }
XLSXPanes >> freezeRows: aNumber columns: anotherNumber [

	((aNumber between: 0 and: XLSXReference maximumRow - 1) and: [ anotherNumber between: 0 and: XLSXReference maximumColumn - 1 ])
		ifFalse: [
				XLSXValueError signal: ('A sheet cannot freeze {1} rows and {2} columns.' format: {
							 aNumber.
							 anotherNumber }) ].
	self change: [
			| panes |
			panes := self panesFor: aNumber columns: anotherNumber.
			self views ifEmpty: [ self addView: panes ] ifNotEmpty: [ :views | views do: [ :each | self put: panes in: each ] ] ]
]

{ #category : 'private' }
XLSXPanes >> panesFor: aNumber columns: anotherNumber [
	"The panes that move are named by their side, and the last one is where the user works."

	| names |
	aNumber + anotherNumber = 0 ifTrue: [ ^ '' ].
	names := Array streamContents: [ :stream |
			         anotherNumber > 0 ifTrue: [ stream nextPut: 'topRight' ].
			         aNumber > 0 ifTrue: [ stream nextPut: 'bottomLeft' ].
			         (anotherNumber > 0 and: [ aNumber > 0 ]) ifTrue: [ stream nextPut: 'bottomRight' ] ].
	^ String streamContents: [ :stream |
			  stream
				  << ('<{1}' format: { (self prefixed: 'pane') }).
			  anotherNumber > 0 ifTrue: [ stream << (' xSplit="{1}"' format: { anotherNumber }) ].
			  aNumber > 0 ifTrue: [ stream << (' ySplit="{1}"' format: { aNumber }) ].
			  stream << (' topLeftCell="{1}" activePane="{2}" state="frozen"/>' format: {
					   (XLSXReference row: aNumber + 1 column: anotherNumber + 1).
					   names last }).
			  names do: [ :each |
					  stream << ('<{1} pane="{2}"/>' format: {
							   (self prefixed: 'selection').
							   each }) ] ]
]

{ #category : 'private' }
XLSXPanes >> put: aString in: aView [
	"The first row on the screen would be the first one that stays, so the view goes back to the start of the sheet. A view of the printed page cannot freeze."

	| names |
	self frame removeAttribute: #topLeftCell of: aView.
	(aView attributeAt: #view) = 'pageLayout' ifTrue: [ self frame removeAttribute: #view of: aView ].
	names := #( #pane #selection ).
	aView elements select: [ :each | names includes: each name ] thenDo: [ :each | self frame removeElement: each ].
	aString ifNotEmpty: [
			aView isEmptyElement
				ifTrue: [ self frame add: aString to: aView ]
				ifFalse: [ self frame insert: aString at: aView contentStart ] ]
]

{ #category : 'accessing' }
XLSXPanes >> rows [

	^ self frameOf: #ySplit
]

{ #category : 'accessing' }
XLSXPanes >> views [

	^ self frame root elementsAt: #sheetViews named: #sheetView
]
