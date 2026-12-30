"
I am a call of CELL or INFO. They tell about the program, the file and the formats of the cells too, for instance `CELL(""filename"")`. What the library does not know of these is not computed.
"
Class {
	#name : 'XLSXHostCallNode',
	#superclass : 'SFCallNode',
	#category : 'XLSX-Computation-Syntax',
	#package : 'XLSX-Computation',
	#tag : 'Syntax'
}

{ #category : 'accessing' }
XLSXHostCallNode >> knownKeys [

	^ name = 'INFO'
		  ifTrue: [ #( 'numfile' ) ]
		  ifFalse: [ #( 'row' 'col' 'address' 'contents' 'type' ) ]
]

{ #category : 'evaluating' }
XLSXHostCallNode >> valueIn: anEvaluation [
	"The first argument says what is asked. CELL without a cell tells about the last one that somebody changed."

	| key |
	arguments ifEmpty: [ ^ super valueIn: anEvaluation ].
	key := (arguments first valueIn: anEvaluation) sfScalarIn: anEvaluation.
	key sfType == #text ifFalse: [ ^ super valueIn: anEvaluation ].
	((self knownKeys includes: key asLowercase) and: [ name = 'INFO' or: [ arguments size > 1 ] ]) ifTrue: [
		^ super valueIn: anEvaluation ].
	^ XLSXComputationStop because: ('the library does not know what {1}("{2}") tells' format: {
				   name.
				   key })
]
