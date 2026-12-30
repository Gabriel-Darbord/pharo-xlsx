"
I am an address in the formula of a name. A file writes the relative references of a name for the cell A1, so the cell above is in the last row of the sheet. I start again at the other side of the sheet, as Excel does.

	(XLSXWrappingAddress row: 1048575 isRelative: true column: 0 isRelative: true) rowFrom: 5. ""4""
"
Class {
	#name : 'XLSXWrappingAddress',
	#superclass : 'SFAddress',
	#category : 'XLSX-Computation-Syntax',
	#package : 'XLSX-Computation',
	#tag : 'Syntax'
}

{ #category : 'instance creation' }
XLSXWrappingAddress class >> from: anAddress [

	^ self
		  row: anAddress row
		  isRelative: anAddress isRowRelative
		  column: anAddress column
		  isRelative: anAddress isColumnRelative
]

{ #category : 'accessing' }
XLSXWrappingAddress >> columnFrom: baseColumn [

	^ (super columnFrom: baseColumn) - 1 \\ self class lastColumn + 1
]

{ #category : 'accessing' }
XLSXWrappingAddress >> rowFrom: baseRow [

	^ (super rowFrom: baseRow) - 1 \\ self class lastRow + 1
]
