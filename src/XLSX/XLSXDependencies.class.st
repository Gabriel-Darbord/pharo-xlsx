"
I know which formulas of a workbook depend on which cells, so that an edit removes the results that may be wrong, and only those. A name, a table and a chain of formulas are followed. A formula whose cells I cannot know, such as one with INDIRECT, counts as depending on all of them.

	(XLSXDependencies on: workbook) dependentsOf: { sheet -> (XLSXArea from: 'A1') }
"
Class {
	#name : 'XLSXDependencies',
	#superclass : 'Object',
	#instVars : [
		'workbook',
		'indexes',
		'names',
		'tables',
		'bound',
		'always'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'accessing' }
XLSXDependencies class >> functionsThatReadAnyCell [
	"The arguments of these functions do not say which cells they read."

	^ #( 'INDIRECT' 'OFFSET' 'GETPIVOTDATA' )
]

{ #category : 'accessing' }
XLSXDependencies class >> functionsThatReadPlaces [
	"The result of these functions depends on where cells and sheets are."

	^ #( 'ROW' 'CELL' 'SHEET' 'SHEETS' 'INFO' )
]

{ #category : 'instance creation' }
XLSXDependencies class >> on: aWorkbook [

	^ self new setWorkbook: aWorkbook
]

{ #category : 'adding' }
XLSXDependencies >> addCell: aCell [

	| dependent tokens targets |
	dependent := XLSXDependent sheet: aCell sheet reference: aCell reference resultArea: aCell resultArea.
	aCell formulaObject isDataTable ifTrue: [ ^ always add: dependent ].
	tokens := aCell formulaObject tokensAt: aCell reference.
	(tokens anySatisfy: [ :each | each isFunctionIn: self class functionsThatReadPlaces ]) ifTrue: [ bound add: dependent ].
	targets := Set new.
	(self addTargetsOf: tokens in: aCell sheet to: targets) ifFalse: [ ^ always add: dependent ].
	targets do: [ :each | (indexes at: each key ifAbsentPut: [ XLSXAreaIndex new ]) add: each value value: dependent ]
]

{ #category : 'visiting' }
XLSXDependencies >> addName: aString in: aSheet to: targets [
	"A name of the sheet hides a name of the workbook. The words true and false, and the variables of LET and LAMBDA, read no cell."

	| mark sheet word name |
	((#( 'true' 'false' ) includes: aString asLowercase) or: [ aString beginsWith: '_xlpm.' ]) ifTrue: [ ^ true ].
	mark := aString lastIndexOf: $!.
	word := aString allButFirst: mark.
	sheet := mark = 0
		         ifTrue: [ aSheet ]
		         ifFalse: [ workbook sheetNamed: (XLSXFormulaReference sheetNamesIn: (aString first: mark)) first ifAbsent: [ nil ] ].
	name := names at: (self keyOf: word in: sheet) ifAbsent: [ names at: (self keyOf: word in: nil) ifAbsent: [ ^ false ] ].
	^ self addNamed: name in: sheet to: targets
]

{ #category : 'private' }
XLSXDependencies >> addNamed: aName in: aSheet to: targets [
	"A name that uses itself has no cells. The name is out of the list while its own formula is read."

	| key |
	key := self keyOf: aName name in: aName sheet.
	names removeKey: key.
	^ [ self addTargetsOf: (XLSXFormulaScanner tokensOf: aName formula) in: aSheet to: targets ] ensure: [ names at: key put: aName ]
]

{ #category : 'visiting' }
XLSXDependencies >> addReference: aReference in: aSheet to: targets [

	aReference isExternal ifTrue: [ ^ true ].
	(self sheetsOf: aReference in: aSheet) do: [ :each | targets add: each -> aReference area ].
	^ true
]

{ #category : 'visiting' }
XLSXDependencies >> addTable: aString in: aSheet to: targets [

	| name |
	name := aString copyUpTo: $[.
	targets add: (tables at: name asLowercase ifAbsent: [ ^ false ]).
	^ true
]

{ #category : 'private' }
XLSXDependencies >> addTargetsOf: tokens in: aSheet to: targets [
	"Add the areas that the words of a formula read, each with its sheet. Answer false when nobody can know them."

	^ tokens allSatisfy: [ :each | each addTargetsIn: aSheet for: self to: targets ]
]

{ #category : 'accessing' }
XLSXDependencies >> dependentsOf: changes placesMoved: aBoolean [
	"The formulas whose result may be wrong after the changes, without those that had none already. A change is a sheet with an area."

	| found pending |
	found := OrderedCollection new.
	(changes isEmpty and: [ aBoolean not ]) ifTrue: [ ^ found ].
	pending := changes asOrderedCollection.
	always do: [ :each | self take: each into: found then: pending ].
	aBoolean ifTrue: [ bound do: [ :each | self take: each into: found then: pending ] ].
	[ pending isEmpty ] whileFalse: [
			| change |
			change := pending removeLast.
			indexes
				at: change key
				ifPresent: [ :index | index intersecting: change value do: [ :each | self take: each into: found then: pending ] ] ].
	^ found
]

{ #category : 'private' }
XLSXDependencies >> keyOf: aString in: aSheet [

	^ {
		  aSheet.
		  aString asLowercase }
]

{ #category : 'initialization' }
XLSXDependencies >> setWorkbook: aWorkbook [

	workbook := aWorkbook.
	indexes := IdentityDictionary new.
	always := OrderedCollection new.
	bound := OrderedCollection new.
	names := Dictionary new.
	workbook names do: [ :each | names at: (self keyOf: each name in: each sheet) put: each ].
	tables := Dictionary new.
	workbook sheets do: [ :sheet | sheet tables do: [ :each | tables at: each name asLowercase put: sheet -> each area ] ].
	workbook sheets do: [ :sheet | sheet formulaCellsDo: [ :cell | self addCell: cell ] ]
]

{ #category : 'private' }
XLSXDependencies >> sheetsOf: aReference in: aSheet [
	"One sheet, or all those between the two ends of Sheet1:Sheet3."

	| sheetNames ends sheets |
	sheetNames := aReference sheetNames.
	sheetNames ifEmpty: [ ^ { aSheet } ].
	ends := sheetNames collect: [ :each | workbook sheetNamed: each ifAbsent: [ ^ #(  ) ] ].
	ends size = 1 ifTrue: [ ^ ends ].
	sheets := workbook allSheets.
	^ sheets
		  copyFrom: ((sheets indexOf: ends first) min: (sheets indexOf: ends second))
		  to: ((sheets indexOf: ends first) max: (sheets indexOf: ends second))
]

{ #category : 'private' }
XLSXDependencies >> take: aDependent into: found then: pending [

	aDependent isStale ifTrue: [ ^ self ].
	aDependent beStale.
	found add: aDependent.
	pending add: aDependent sheet -> aDependent resultArea
]
