"
I am an engine that goes on when a formula cannot be computed: its cell gets an `XLSXNotComputed`, and so do the cells that read it.
"
Class {
	#name : 'XLSXComputationEngine',
	#superclass : 'SFEngine',
	#category : 'XLSX-Computation-Engine',
	#package : 'XLSX-Computation',
	#tag : 'Engine'
}

{ #category : 'private' }
XLSXComputationEngine >> evaluateAgain: aFormulaCell [
	"The answer nil means that the cell has its value. A failure inside a function of the library is no reason to lose the other results."

	^ [
		  [ super evaluateAgain: aFormulaCell ]
			  on: Error
			  do: [ :error | self leave: aFormulaCell with: (XLSXNotComputed because: 'the library failed: ' , error description) ] ]
		  on: XLSXComputationStop
		  do: [ :stop | self leave: aFormulaCell with: stop cellValue ]
]

{ #category : 'private' }
XLSXComputationEngine >> leave: aFormulaCell with: aNotComputed [
	"The answer nil means that the cell needs no other cell any more."

	self store: (aNotComputed forSheet: aFormulaCell sheet row: aFormulaCell row column: aFormulaCell column) in: aFormulaCell.
	^ nil
]

{ #category : 'circles' }
XLSXComputationEngine >> setCircular: aFormulaCell [
	"Excel warns and shows zero. A program is better off without a value."

	self leave: aFormulaCell with: (XLSXNotComputed because: 'the cell needs its own value')
]

{ #category : 'spilling' }
XLSXComputationEngine >> store: aValue in: aFormulaCell [

	aValue sfType == #notComputed ifFalse: [ aFormulaCell sheet checkSizeOf: aValue in: aFormulaCell ].
	super store: aValue in: aFormulaCell
]
