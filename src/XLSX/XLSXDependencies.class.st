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
		'always',
		'nameTokens',
		'numberOfWords',
		'maximumNumberOfWords',
		'ordered',
		'volatile',
		'numberOfCells',
		'numberOfRenewals',
		'rowIndexes',
		'arrays'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'accessing' }
XLSXDependencies class >> maximumNumberOfWords [
	"The words that I read for one workbook, with the places where I note them. Beyond that, each edit removes the result of a formula."

	^ 20000000
]

{ #category : 'instance creation' }
XLSXDependencies class >> on: aWorkbook [

	^ self on: aWorkbook maximumNumberOfWords: self maximumNumberOfWords
]

{ #category : 'instance creation' }
XLSXDependencies class >> on: aWorkbook maximumNumberOfWords: anInteger [
	"The formulas that come after so many words count as depending on all cells."

	^ self new setWorkbook: aWorkbook maximumNumberOfWords: anInteger
]

{ #category : 'adding' }
XLSXDependencies >> addCell: aCell [

	self noteArrayAround: (self addFormulaOf: aCell)
]

{ #category : 'adding' }
XLSXDependencies >> addFormulaOf: aCell [
	"Answer the dependent. After too many words, I no longer look at the formulas: a small file can hold a long formula that very many cells share. Such a formula may use NOW too."

	| dependent targets isKnown |
	numberOfCells := numberOfCells + 1.
	dependent := XLSXDependent sheet: aCell sheet reference: aCell reference resultArea: aCell resultArea.
	aCell formulaObject isDataTable ifTrue: [ ^ always add: dependent ].
	numberOfWords > maximumNumberOfWords ifTrue: [
			volatile add: dependent.
			^ always add: dependent ].
	targets := XLSXFormulaTargets of: dependent in: self.
	isKnown := targets addTokens: (aCell formulaObject tokensAt: aCell reference).
	numberOfWords := numberOfWords + targets numberOfWords.
	targets isVolatile ifTrue: [ volatile add: dependent ].
	isKnown ifFalse: [ ^ always add: dependent ].
	targets dependsOnPlaces ifTrue: [ bound add: dependent ].
	targets dependsOnOrder ifTrue: [ ordered add: dependent ].
	self note: dependent at: targets areas in: indexes.
	targets dependsOnHiddenRows ifTrue: [ self note: dependent at: targets areas in: rowIndexes ].
	^ dependent
]

{ #category : 'adding' }
XLSXDependencies >> addFormulasOf: aSheet [
	"The formula of an array comes before all the others in its area. I look at the areas when I know them all, because each new one makes the index sort them again. No edit makes an array formula."

	| index others |
	others := OrderedCollection new.
	aSheet formulaCellsDo: [ :cell |
			| dependent |
			dependent := self addFormulaOf: cell.
			dependent resultArea isOneCell ifFalse: [
					index := arrays at: aSheet ifAbsentPut: [ XLSXCoverIndex new ].
					index add: dependent resultArea value: dependent ].
			index ifNotNil: [ others add: dependent ] ].
	others do: [ :each | self noteArrayAround: each ]
]

{ #category : 'accessing' }
XLSXDependencies >> dependentsOf: changes placesMoved: aBoolean toggledRows: rows [
	"The formulas whose result may be wrong after the changes, without those that had none already. A change is a sheet with an area. The rows that are hidden now, or no more, are such areas too."

	| found pending |
	found := OrderedCollection new.
	(changes isEmpty and: [ rows isEmpty and: [ aBoolean not ] ]) ifTrue: [ ^ found ].
	pending := changes asOrderedCollection.
	always do: [ :each | self take: each into: found then: pending ].
	always := OrderedCollection new.
	aBoolean ifTrue: [
			bound do: [ :each | self take: each into: found then: pending ].
			bound := OrderedCollection new ].
	rows do: [ :each |
			self
				takeFrom: rowIndexes
				at: each
				into: found
				then: pending ].
	self follow: pending into: found.
	^ found
]

{ #category : 'private' }
XLSXDependencies >> follow: pending into: found [
	"Add the formulas that read these places, those that read them, and so on."

	[ pending isEmpty ] whileFalse: [
			self
				takeFrom: indexes
				at: pending removeLast
				into: found
				then: pending ]
]

{ #category : 'testing' }
XLSXDependencies >> isAddedSheet: aSheetOrNil [
	"Whether the workbook has the sheet only since its last results. A formula that names it did not find it then."

	^ workbook isAddedSheet: aSheetOrNil
]

{ #category : 'testing' }
XLSXDependencies >> isWorn [
	"Whether it is better to make another object like me. Each renewal leaves something of the old places behind."

	^ numberOfRenewals > (numberOfCells max: 1000)
]

{ #category : 'private' }
XLSXDependencies >> keyOf: aString in: aSheet [

	^ {
		  aSheet.
		  aString asLowercase }
]

{ #category : 'private' }
XLSXDependencies >> note: aDependent at: areas in: someIndexes [

	areas do: [ :each |
			numberOfWords := numberOfWords
			                 + ((someIndexes at: each key ifAbsentPut: [ XLSXDependentIndex new ]) add: each value value: aDependent) ]
]

{ #category : 'private' }
XLSXDependencies >> noteArrayAround: aDependent [
	"In a wrong file, an array formula fills cells that have another formula, or that another array fills. These formulas share their cells, so they lose their results together."

	| sheet area |
	sheet := aDependent sheet.
	area := aDependent resultArea.
	area isOneCell ifTrue: [
			| index |
			index := arrays at: sheet ifAbsent: [ ^ self ].
			(index valueAtRow: area firstRow column: area firstColumn) ifNil: [ ^ self ] ].
	self note: aDependent at: { (sheet -> area) } in: indexes
]

{ #category : 'adding' }
XLSXDependencies >> noteNewOrder [
	"The sheets have another order, so the formulas that use many sheets count as those that depend on places."

	bound addAll: ordered.
	ordered := OrderedCollection new
]

{ #category : 'accessing' }
XLSXDependencies >> renewCell: aCell [
	"The formula has a result again, which the next edit may make wrong. Its words count only the first time."

	| words |
	words := numberOfWords.
	self addCell: aCell.
	numberOfWords := words.
	numberOfCells := numberOfCells - 1.
	numberOfRenewals := numberOfRenewals + 1
]

{ #category : 'initialization' }
XLSXDependencies >> setWorkbook: aWorkbook maximumNumberOfWords: anInteger [

	workbook := aWorkbook.
	maximumNumberOfWords := anInteger.
	indexes := IdentityDictionary new.
	rowIndexes := IdentityDictionary new.
	arrays := IdentityDictionary new.
	always := OrderedCollection new.
	bound := OrderedCollection new.
	ordered := OrderedCollection new.
	volatile := OrderedCollection new.
	nameTokens := IdentityDictionary new.
	numberOfWords := numberOfCells := numberOfRenewals := 0.
	names := Dictionary new.
	workbook names do: [ :each | names at: (self keyOf: each name in: each sheet) put: each ].
	tables := Dictionary new.
	workbook sheets do: [ :sheet | sheet tables do: [ :each | tables at: each name asLowercase put: sheet -> each area ] ].
	workbook sheets do: [ :sheet | self addFormulasOf: sheet ]
]

{ #category : 'accessing' }
XLSXDependencies >> sheetOfPrefix: aString [
	"The sheet before an exclamation mark, or nil."

	^ workbook sheetNamed: (XLSXFormulaReference sheetNamesIn: aString) first ifAbsent: [ nil ]
]

{ #category : 'accessing' }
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

{ #category : 'accessing' }
XLSXDependencies >> tableNamed: aString ifAbsent: aBlock [
	"The sheet of the table with its area."

	^ tables at: aString asLowercase ifAbsent: aBlock
]

{ #category : 'private' }
XLSXDependencies >> take: aDependent into: found then: pending [

	aDependent isStale ifTrue: [ ^ self ].
	aDependent beStale.
	found add: aDependent.
	pending add: aDependent sheet -> aDependent resultArea
]

{ #category : 'private' }
XLSXDependencies >> takeFrom: someIndexes at: aChange into: found then: pending [
	"Take the formulas that read this place."

	someIndexes
		at: aChange key
		ifPresent: [ :index | index takeIntersecting: aChange value do: [ :each | self take: each into: found then: pending ] ]
]

{ #category : 'accessing' }
XLSXDependencies >> tokensOfName: aName [
	"The words of its formula. They are kept, because many cells may use the name."

	^ nameTokens at: aName ifAbsentPut: [ XLSXFormulaScanner tokensOf: aName formula ]
]

{ #category : 'accessing' }
XLSXDependencies >> volatileDependents [
	"The formulas with NOW, RAND and the like, and those that depend on them. Their results may be wrong although no cell changed."

	| found pending |
	found := OrderedCollection new.
	volatile ifEmpty: [ ^ found ].
	pending := OrderedCollection new.
	volatile , always do: [ :each | self take: each into: found then: pending ].
	volatile := OrderedCollection new.
	always := OrderedCollection new.
	self follow: pending into: found.
	^ found
]

{ #category : 'enumerating' }
XLSXDependencies >> withoutName: aString in: aSheet do: aBlock ifAbsent: anotherBlock [
	"Evaluate the block with the name, which I do not know during that time. A name of the sheet hides a name of the workbook."

	| name key |
	name := names
		        at: (self keyOf: aString in: aSheet)
		        ifAbsent: [ names at: (self keyOf: aString in: nil) ifAbsent: [ ^ anotherBlock value ] ].
	key := self keyOf: name name in: name sheet.
	names removeKey: key.
	^ [ aBlock value: name ] ensure: [ names at: key put: name ]
]
