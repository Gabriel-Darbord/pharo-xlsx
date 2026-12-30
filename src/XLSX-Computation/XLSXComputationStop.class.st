"
I stop the computation of a formula that needs something that is not there: a function, a macro, another workbook, or a cell without a value for such a reason. The engine catches me and goes on with the next formula.

I am no Error, so that no function takes me for a failure of its own: `IFERROR(MACRO(),0)` is not computed either.

	XLSXComputationStop signalValue: (XLSXNotComputed because: 'the formula reads another workbook')
"
Class {
	#name : 'XLSXComputationStop',
	#superclass : 'Exception',
	#instVars : [
		'cellValue'
	],
	#category : 'XLSX-Computation-Engine',
	#package : 'XLSX-Computation',
	#tag : 'Engine'
}

{ #category : 'signalling' }
XLSXComputationStop class >> because: aString [

	^ self signalValue: (XLSXNotComputed because: aString)
]

{ #category : 'signalling' }
XLSXComputationStop class >> signalValue: aNotComputed [

	^ self new
		  cellValue: aNotComputed;
		  signal: aNotComputed reason
]

{ #category : 'accessing' }
XLSXComputationStop >> cellValue [
	"What the cell gets, an XLSXNotComputed."

	^ cellValue
]

{ #category : 'accessing' }
XLSXComputationStop >> cellValue: aNotComputed [

	cellValue := aNotComputed
]
