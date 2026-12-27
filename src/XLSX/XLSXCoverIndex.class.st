"
I find an area of a sheet that holds a cell. When several do, I give one of them, and I do not look at the others. So the areas of a damaged file, which may cross each other, do not make me slow.

	index := XLSXCoverIndex new.
	index add: (XLSXArea from: 'A1:B9') value: #first.
	index valueAtRow: 3 column: 2	""#first""
"
Class {
	#name : 'XLSXCoverIndex',
	#superclass : 'XLSXColumnBlocks',
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'private' }
XLSXCoverIndex >> newBlock [

	^ XLSXCoverRows new
]

{ #category : 'accessing' }
XLSXCoverIndex >> valueAtRow: aRow column: aColumn [
	"The value of one area that holds the cell, or nil. The largest block has all the columns of a sheet."

	blocks ifEmpty: [ ^ nil ].
	0 to: 14 do: [ :level |
			blocks
				at: (self keyOf: (aColumn - 1 bitShift: level negated) at: level)
				ifPresent: [ :rows | (rows at: aRow) ifNotNil: [ :value | ^ value ] ] ].
	^ nil
]
