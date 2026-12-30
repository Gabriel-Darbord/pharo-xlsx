"
I am the value of a cell that cannot be computed. I know why, and which cell is the first that could not be computed.

No formula ever computes with me: who reads a cell that has me is not computed either, for the same reason.

	XLSXNotComputed because: 'the formula reads another workbook'
"
Class {
	#name : 'XLSXNotComputed',
	#superclass : 'SFValue',
	#instVars : [
		'reason',
		'sheet',
		'row',
		'column'
	],
	#category : 'XLSX-Computation-Engine',
	#package : 'XLSX-Computation',
	#tag : 'Engine'
}

{ #category : 'instance creation' }
XLSXNotComputed class >> because: aString [

	^ self new setReason: aString
]

{ #category : 'accessing' }
XLSXNotComputed >> column [

	^ column
]

{ #category : 'copying' }
XLSXNotComputed >> forSheet: aSheet row: rowNumber column: columnNumber [
	"The value for this cell. It stays the same when another cell had it before. A value that already names its cell only gets the sheet."

	sheet ifNotNil: [ ^ self ].
	^ self copy setSheet: aSheet row: (row ifNil: [ rowNumber ]) column: (column ifNil: [ columnNumber ])
]

{ #category : 'printing' }
XLSXNotComputed >> printOn: aStream [

	super printOn: aStream.
	aStream << '(' << reason << ')'
]

{ #category : 'accessing' }
XLSXNotComputed >> reason [
	"Why there is no value, as a sentence without its point."

	^ reason
]

{ #category : 'accessing' }
XLSXNotComputed >> row [

	^ row
]

{ #category : 'initialization' }
XLSXNotComputed >> setReason: aString [

	reason := aString
]

{ #category : 'initialization' }
XLSXNotComputed >> setRow: rowNumber column: columnNumber [
	"The cell that could not be computed, when another cell shows it."

	row := rowNumber.
	column := columnNumber
]

{ #category : 'initialization' }
XLSXNotComputed >> setSheet: aSheet row: rowNumber column: columnNumber [

	sheet := aSheet.
	row := rowNumber.
	column := columnNumber
]

{ #category : 'converting' }
XLSXNotComputed >> sfType [

	^ #notComputed
]

{ #category : 'accessing' }
XLSXNotComputed >> sheet [
	"The sheet of the first cell that could not be computed."

	^ sheet
]
