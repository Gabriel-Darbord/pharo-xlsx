"
I find the areas that the formula of one cell reads, each with its sheet. I follow the names and the tables of the workbook. A name without dollar signs is read from the place of the cell. I follow each name once, and I give up after too many words, because a small file can hold names that use each other billions of times.

	targets := XLSXFormulaTargets of: dependent in: dependencies.
	(targets addTokens: tokens) ifTrue: [ targets areas ].	""false when I cannot know all the areas""
	targets dependsOnPlaces	""whether the result may change when only the places of cells change""
"
Class {
	#name : 'XLSXFormulaTargets',
	#superclass : 'Object',
	#instVars : [
		'dependencies',
		'dependent',
		'sheet',
		'areas',
		'dependsOnPlaces',
		'followed',
		'numberOfWords',
		'isInArgument',
		'dependsOnOrder',
		'isVolatile',
		'dependsOnHiddenRows'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'accessing' }
XLSXFormulaTargets class >> functionsThatExtendTheirCells [
	"The third argument of these functions gives only the first cell. The cells read from there have the shape of the first argument."

	^ #( 'SUMIF' 'AVERAGEIF' )
]

{ #category : 'accessing' }
XLSXFormulaTargets class >> functionsThatLeaveOutHiddenRows [
	"The result of these functions depends on which rows are hidden."

	^ #( 'SUBTOTAL' 'AGGREGATE' )
]

{ #category : 'accessing' }
XLSXFormulaTargets class >> functionsThatReadAnyCell [
	"The arguments of these functions do not say which cells they read."

	^ #( 'INDIRECT' 'OFFSET' 'GETPIVOTDATA' )
]

{ #category : 'accessing' }
XLSXFormulaTargets class >> functionsThatReadPlaces [
	"The result of these functions depends on where cells and sheets are, or on the text of a formula, which says where."

	^ #( 'ROW' 'COLUMN' 'CELL' 'SHEET' 'SHEETS' 'INFO' 'FORMULATEXT' )
]

{ #category : 'accessing' }
XLSXFormulaTargets class >> maximumNumberOfWords [
	"The words that I read for one formula, with those of its names. A formula that Excel opens has at most 8192."

	^ 10000
]

{ #category : 'instance creation' }
XLSXFormulaTargets class >> of: aDependent in: someDependencies [

	^ self new setDependent: aDependent dependencies: someDependencies
]

{ #category : 'accessing' }
XLSXFormulaTargets class >> volatileFunctions [
	"The result of these functions may be another one each time."

	^ #( 'NOW' 'TODAY' 'RAND' 'RANDBETWEEN' 'RANDARRAY' )
]

{ #category : 'extending' }
XLSXFormulaTargets >> addExtendedAreaFor: arguments [
	"The first argument is tested, and the third is added. Answer false when I cannot know the areas."

	| tested added rows columns |
	(arguments size < 3 or: [ arguments third isEmpty ]) ifTrue: [ ^ true ].
	(arguments first , arguments third anySatisfy: [ :each | each isVariable ]) ifTrue: [ ^ false ].
	tested := self areasOf: arguments first ifUnknown: [ ^ false ].
	added := self areasOf: arguments third ifUnknown: [ ^ false ].
	tested ifEmpty: [ ^ added isEmpty ].
	rows := (tested collect: [ :each | each value numberOfRows ]) max - 1.
	columns := (tested collect: [ :each | each value numberOfColumns ]) max - 1.
	added do: [ :each |
			areas add: each key -> (self
					 extend: each value
					 givenBy: arguments third
					 rows: rows
					 columns: columns) ].
	^ true
]

{ #category : 'extending' }
XLSXFormulaTargets >> addExtendedAreasOf: tokens [
	"Answer false when nobody can know the areas."

	tokens withIndexDo: [ :each :index |
			(each isFunctionIn: self class functionsThatExtendTheirCells) ifTrue: [
				(self addExtendedAreaFor: (self argumentsIn: tokens from: index + 2)) ifFalse: [ ^ false ] ] ].
	^ true
]

{ #category : 'private' }
XLSXFormulaTargets >> addFormulaOfName: aName in: aSheet [
	"The file writes the formula of a name for the cell A1. The cells of an array formula may each read another cell. The areas of a name are the same each time that the formula uses it."

	| key tokens isKnown |
	key := {
		       aName.
		       aSheet }.
	followed at: key ifPresent: [ :known | ^ known ].
	tokens := dependencies tokensOfName: aName.
	isKnown := true.
	(tokens anySatisfy: [ :each | each isRelative ]) ifTrue: [
			isKnown := dependent resultArea isOneCell.
			dependsOnPlaces := true.
			tokens := tokens collect: [ :each | each movedByRows: dependent reference row - 1 columns: dependent reference column - 1 ] ].
	(self addTokens: tokens in: aSheet) ifFalse: [ isKnown := false ].
	^ followed at: key put: isKnown
]

{ #category : 'adding' }
XLSXFormulaTargets >> addFunction: aToken [
	"A name of the workbook may be a function too, made with LAMBDA. A SUMIF inside an argument of another one would make me follow the same words again and again, so I give up."

	(aToken isFunctionIn: self class volatileFunctions) ifTrue: [ isVolatile := true ].
	(aToken isFunctionIn: self class functionsThatReadAnyCell) ifTrue: [ ^ false ].
	(isInArgument and: [ aToken isFunctionIn: self class functionsThatExtendTheirCells ]) ifTrue: [ ^ false ].
	(aToken isFunctionIn: self class functionsThatReadPlaces) ifTrue: [ dependsOnPlaces := true ].
	(aToken isFunctionIn: self class functionsThatLeaveOutHiddenRows) ifTrue: [ dependsOnHiddenRows := true ].
	^ self addName: aToken text ifAbsent: [ true ]
]

{ #category : 'adding' }
XLSXFormulaTargets >> addName: aToken [
	"The words true and false, and the variables of LET and LAMBDA, read no cell. A table alone means all its data."

	((#( 'true' 'false' ) includes: aToken text asLowercase) or: [ aToken isVariable ]) ifTrue: [ ^ true ].
	^ self addName: aToken text ifAbsent: [ self addTable: aToken text ]
]

{ #category : 'private' }
XLSXFormulaTargets >> addName: aString ifAbsent: aBlock [
	"A name that uses itself has no cells. The name is out of the list while its own formula is read. A name of the workbook may stand after the name of any sheet that it has."

	| mark home |
	mark := aString lastIndexOf: $!.
	home := mark = 0
		        ifTrue: [ sheet ]
		        ifFalse: [ dependencies sheetOfPrefix: (aString first: mark) ].
	(mark > 0 and: [ home isNil or: [ dependencies isAddedSheet: home ] ]) ifTrue: [ dependsOnPlaces := true ].
	^ dependencies
		  withoutName: (aString allButFirst: mark)
		  in: home
		  do: [ :name | self addFormulaOfName: name in: home ]
		  ifAbsent: aBlock
]

{ #category : 'adding' }
XLSXFormulaTargets >> addReference: aReference [
	"A reference to many sheets counts as many words. A sheet that the workbook does not have may be added later, or was added a moment ago."

	| sheets area |
	aReference isExternal ifTrue: [ ^ true ].
	sheets := dependencies sheetsOf: aReference in: sheet.
	(sheets isEmpty or: [ aReference sheetNames isNotEmpty and: [ sheets anySatisfy: [ :each | dependencies isAddedSheet: each ] ] ])
		ifTrue: [ dependsOnPlaces := true ].
	numberOfWords := numberOfWords + (sheets size - 1 max: 0).
	numberOfWords > self class maximumNumberOfWords ifTrue: [ ^ false ].
	sheets size > 1 ifTrue: [ dependsOnOrder := true ].
	area := aReference area.
	areas addAll: (sheets collect: [ :each | each -> area ]).
	^ true
]

{ #category : 'adding' }
XLSXFormulaTargets >> addTable: aString [

	areas add: (dependencies tableNamed: (aString copyUpTo: $[) ifAbsent: [ ^ false ]).
	^ true
]

{ #category : 'adding' }
XLSXFormulaTargets >> addTokens: tokens [
	"Add the areas that the words of a formula read. Answer false when I cannot know them. I look at the other words too then, because one may be a function such as NOW. When there are too many words, nobody looks at the rest, so it may have such a function."

	| isKnown |
	numberOfWords := numberOfWords + tokens size.
	isKnown := true.
	tokens do: [ :each |
			numberOfWords > self class maximumNumberOfWords ifTrue: [
					isVolatile := true.
					^ false ].
			(each addTargetsTo: self) ifFalse: [ isKnown := false ] ].
	^ isKnown and: [ self addExtendedAreasOf: tokens ]
]

{ #category : 'adding' }
XLSXFormulaTargets >> addTokens: tokens in: aSheet [
	"A word without the name of a sheet is of this sheet."

	| previous |
	previous := sheet.
	sheet := aSheet.
	^ [ self addTokens: tokens ] ensure: [ sheet := previous ]
]

{ #category : 'accessing' }
XLSXFormulaTargets >> areas [
	"The sheets, each with an area. The same area may come more than once."

	^ areas
]

{ #category : 'extending' }
XLSXFormulaTargets >> areasOf: tokens ifUnknown: aBlock [
	"The areas of one argument alone."

	| allAreas allFollowed |
	allAreas := areas.
	allFollowed := followed.
	areas := OrderedCollection new.
	followed := Dictionary new.
	isInArgument := true.
	^ [
		  (self addTokens: tokens)
			  ifTrue: [ areas ]
			  ifFalse: [ aBlock value ] ] ensure: [
			  areas := allAreas.
			  followed := allFollowed.
			  isInArgument := false ]
]

{ #category : 'extending' }
XLSXFormulaTargets >> argumentsIn: tokens from: start [
	"The words of each argument, without spaces. The start is after the parenthesis that opens."

	| arguments depth |
	arguments := OrderedCollection with: OrderedCollection new.
	depth := 1.
	tokens from: start to: tokens size do: [ :each |
			| text |
			text := each text.
			(#( '(' '{' ) includes: text) ifTrue: [ depth := depth + 1 ].
			(#( ')' '}' ) includes: text) ifTrue: [
					depth := depth - 1.
					depth = 0 ifTrue: [ ^ arguments ] ].
			(depth = 1 and: [ text = ',' ])
				ifTrue: [ arguments add: OrderedCollection new ]
				ifFalse: [ text isAllSeparators ifFalse: [ arguments last add: each ] ] ].
	^ arguments
]

{ #category : 'testing' }
XLSXFormulaTargets >> dependsOnHiddenRows [
	"Whether the result may change when a row of my areas is hidden or shown again."

	^ dependsOnHiddenRows
]

{ #category : 'accessing' }
XLSXFormulaTargets >> dependsOnOrder [
	"Whether the formula reads many sheets one after the other, as TEXTJOIN(""-"",1,May:July!A1) does."

	^ dependsOnOrder
]

{ #category : 'testing' }
XLSXFormulaTargets >> dependsOnPlaces [
	"Whether the result may change when only the places of cells change."

	^ dependsOnPlaces
]

{ #category : 'extending' }
XLSXFormulaTargets >> extend: anArea givenBy: tokens rows: rows columns: columns [
	"Only a plain reference says which cell is the first. With another formula, any cell of the area may be."

	^ (tokens size = 1 and: [ tokens first isReference ])
		  ifTrue: [ (anArea first asXLSXArea grownByRows: rows columns: columns) including: anArea last ]
		  ifFalse: [ anArea grownByRows: rows columns: columns ]
]

{ #category : 'testing' }
XLSXFormulaTargets >> isVolatile [
	"Whether the result may change although no cell does."

	^ isVolatile
]

{ #category : 'accessing' }
XLSXFormulaTargets >> numberOfWords [
	"The words that I read until now."

	^ numberOfWords
]

{ #category : 'initialization' }
XLSXFormulaTargets >> setDependent: aDependent dependencies: someDependencies [

	dependent := aDependent.
	dependencies := someDependencies.
	sheet := aDependent sheet.
	areas := OrderedCollection new.
	followed := Dictionary new.
	numberOfWords := 0.
	isInArgument := false.
	dependsOnPlaces := dependsOnOrder := dependsOnHiddenRows := isVolatile := false
]
