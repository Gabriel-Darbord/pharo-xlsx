"
I tell why the formula of a cell has no result. My source is the first cell that could not be computed: my own cell, or one that it reads, directly or not.

	workbook compute notComputed do: [ :each |
		Transcript show: each cell reference asString; show: ' '; show: each reason; cr ]
"
Class {
	#name : 'XLSXMissingResult',
	#superclass : 'Object',
	#instVars : [
		'cell',
		'reason',
		'source'
	],
	#category : 'XLSX-Computation-Computing',
	#package : 'XLSX-Computation',
	#tag : 'Computing'
}

{ #category : 'instance creation' }
XLSXMissingResult class >> cell: aCell value: aNotComputed [

	^ self new setCell: aCell value: aNotComputed
]

{ #category : 'accessing' }
XLSXMissingResult >> address [
	"Where the cell is, for a person: `Sheet1!B2`."

	^ self addressOf: cell sheet name -> cell reference
]

{ #category : 'private' }
XLSXMissingResult >> addressOf: anAssociation [

	^ '{1}!{2}' format: {
			  anAssociation key.
			  anAssociation value }
]

{ #category : 'accessing' }
XLSXMissingResult >> cell [
	"The cell whose formula has no result."

	^ cell
]

{ #category : 'testing' }
XLSXMissingResult >> isSource [
	"Whether the reason is in the formula of my cell, and not in a cell that it reads."

	^ self source = self address
]

{ #category : 'printing' }
XLSXMissingResult >> printOn: aStream [

	aStream << self address << ': '.
	self isSource ifFalse: [ aStream << 'reads ' << self source << ', where ' ].
	aStream << reason
]

{ #category : 'accessing' }
XLSXMissingResult >> reason [
	"Why my source has no result."

	^ reason
]

{ #category : 'initialization' }
XLSXMissingResult >> setCell: aCell value: aNotComputed [

	cell := aCell.
	reason := aNotComputed reason.
	source := aNotComputed sheet name -> (XLSXReference row: aNotComputed row column: aNotComputed column)
]

{ #category : 'accessing' }
XLSXMissingResult >> source [
	"The address of the first cell that could not be computed."

	^ self addressOf: source
]
