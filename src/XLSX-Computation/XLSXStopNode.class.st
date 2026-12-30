"
I am a part of a formula, or a whole one, that cannot be computed. I stop the computation when somebody asks for my value.

	XLSXStopNode text: 'TABLE(A1,B1)' because: 'it is a data table'
"
Class {
	#name : 'XLSXStopNode',
	#superclass : 'SFNode',
	#instVars : [
		'reason',
		'text'
	],
	#category : 'XLSX-Computation-Syntax',
	#package : 'XLSX-Computation',
	#tag : 'Syntax'
}

{ #category : 'instance creation' }
XLSXStopNode class >> text: aString because: aReason [

	^ self new setText: aString reason: aReason
]

{ #category : 'testing' }
XLSXStopNode >> canBeReference [

	^ true
]

{ #category : 'initialization' }
XLSXStopNode >> setText: aString reason: aReason [

	text := aString.
	reason := aReason
]

{ #category : 'evaluating' }
XLSXStopNode >> valueIn: anEvaluation [

	^ XLSXComputationStop because: reason
]

{ #category : 'writing' }
XLSXStopNode >> writeOn: aWriter [

	aWriter write: text
]
