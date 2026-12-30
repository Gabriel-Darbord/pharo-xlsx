"
I read the formulas of a file, and mark the calls of functions that the library does not have. My library is that of SpreadsheetFormulas without the functions that only LibreOffice has.

To add a function, write it in a subclass of `SFFunctions` and send `reset` to `SFLibrary`.
"
Class {
	#name : 'XLSXComputationSyntax',
	#superclass : 'SFExcelFileSyntax',
	#classInstVars : [
		'library',
		'sourceLibrary'
	],
	#category : 'XLSX-Computation-Syntax',
	#package : 'XLSX-Computation',
	#tag : 'Syntax'
}

{ #category : 'accessing' }
XLSXComputationSyntax class >> library [
	"The functions that Excel has. I take them again when somebody reset the library."

	sourceLibrary == SFLibrary default ifTrue: [ ^ library ].
	library := SFLibrary new.
	(SFFunctions allSubclasses copyWithout: SFLibreOfficeFunctions) do: [ :each | library addFunctionsOf: each ].
	sourceLibrary := SFLibrary default.
	^ library
]

{ #category : 'accessing' }
XLSXComputationSyntax class >> reasonAgainst: aFunctionName [
	"A function with a prefix is one of Excel. Without one, it may be a macro."

	| shortName |
	shortName := self default withoutPrefix: aFunctionName asUppercase.
	^ (aFunctionName asLowercase beginsWith: '_xlfn.')
		  ifTrue: [ 'the library has no function ' , shortName ]
		  ifFalse: [ shortName , ' is a macro, or a function that the library does not have' ]
]

{ #category : 'parsing' }
XLSXComputationSyntax >> callOf: aString arguments: arguments separatorSpaces: spaces [

	| name |
	name := self functionNamed: aString argumentCount: arguments size.
	^ (self classOfCall: name) ifNil: [ super callOf: aString arguments: arguments separatorSpaces: spaces ] ifNotNil: [ :class |
			  class
				  name: name
				  written: aString
				  arguments: arguments
				  separatorSpaces: spaces ]
]

{ #category : 'parsing' }
XLSXComputationSyntax >> classOfCall: aName [
	"The class of a node that takes care, or nil for a function without surprises. SINGLE and ANCHORARRAY are operators."

	(#( 'CELL' 'INFO' ) includes: aName) ifTrue: [ ^ XLSXHostCallNode ].
	(#( 'SINGLE' 'ANCHORARRAY' ) includes: aName) ifTrue: [ ^ nil ].
	^ (self class library includes: aName) ifFalse: [ XLSXUnknownCallNode ]
]

{ #category : 'parsing' }
XLSXComputationSyntax >> nameOn: aPrefix name: aString [
	"The name of a function can be an argument, as in `MAP(A1:A9,_xleta.ABS)`."

	((#( '_xleta.' '_xlfn.' '_xludf.' ) anySatisfy: [ :each | aString asLowercase beginsWith: each ]) and: [
		 (self class library includes: (self withoutPrefix: aString asUppercase)) not ]) ifTrue: [
		^ XLSXStopNode text: aString because: (self class reasonAgainst: aString) ].
	^ super nameOn: aPrefix name: aString
]
