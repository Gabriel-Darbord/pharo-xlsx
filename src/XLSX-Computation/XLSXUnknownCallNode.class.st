"
I am a call of something that is no function of the library: a variable or a name with a LAMBDA, which I call, or else a macro or a function that the library lacks. Excel may know it, so the answer is not `#NAME?`: the formula is not computed.
"
Class {
	#name : 'XLSXUnknownCallNode',
	#superclass : 'SFCallNode',
	#category : 'XLSX-Computation-Syntax',
	#package : 'XLSX-Computation',
	#tag : 'Syntax'
}

{ #category : 'evaluating' }
XLSXUnknownCallNode >> valueIn: anEvaluation [

	((anEvaluation variables includesKey: name) or: [
		 (anEvaluation workbook definitionNamed: name onSheet: anEvaluation sheet) isNotNil ]) ifTrue: [ ^ super valueIn: anEvaluation ].
	^ XLSXComputationStop because: (XLSXComputationSyntax reasonAgainst: written)
]
