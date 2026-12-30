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

	aValue sfType == #notComputed ifTrue: [ ^ super store: aValue in: aFormulaCell ].
	aFormulaCell sheet checkSizeOf: aValue in: aFormulaCell.
	super store: (self valueInFileFor: aValue) in: aFormulaCell
]

{ #category : 'private' }
XLSXComputationEngine >> valueInFileFor: aValue [
	"The value that the file can hold in a cell. The cells that read it now must see what those see that read the file later. The first versions of the format have eight errors, and Excel writes #VALUE! for a later one."

	| type |
	type := aValue sfType.
	type == #array ifTrue: [ ^ aValue collect: [ :each | self valueInFileFor: each ] ].
	(type == #text and: [ aValue size > XLSXContent maximumStringSize ]) ifTrue: [ ^ SFError value ].
	(type == #number and: [ aValue asFloat isFinite not ]) ifTrue: [ ^ SFError number ].
	(type == #error and: [
		 (#( '#NULL!' '#DIV/0!' '#VALUE!' '#REF!' '#NAME?' '#NUM!' '#N/A' '#GETTING_DATA' ) includes: aValue code) not ]) ifTrue: [
		^ SFError value ].
	^ aValue
]
