"
I plan the new formulas of the cells of one sheet. Cells that share a formula go on sharing it when one text is still right for all of them. If not, each gets its own.
"
Class {
	#name : 'XLSXCellFormulaShift',
	#superclass : 'Object',
	#instVars : [
		'plan',
		'shift',
		'sheet',
		'groups'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'instance creation' }
XLSXCellFormulaShift class >> plan: aPlan sheet: aSheet [

	^ self new setPlan: aPlan sheet: aSheet
]

{ #category : 'private' }
XLSXCellFormulaShift >> addToItsGroup: aCell [

	| formula |
	formula := aCell formulaObject.
	formula isMaster ifFalse: [
			formula checkMasterAt: aCell reference.
			formula := formula master ].
	(groups at: formula ifAbsentPut: [ OrderedCollection new ]) add: aCell
]

{ #category : 'planning' }
XLSXCellFormulaShift >> checkAreaOf: aCell [
	"Without the area I cannot tell which cells the formula fills. A damaged file can give one that no sheet has."

	aCell formulaObject area ifNil: [
			plan refuse: ('the array formula of the cell {1} of the sheet {2} has no area that a sheet can have' format: {
						 aCell reference.
						 sheet name printString }) ]
]

{ #category : 'planning' }
XLSXCellFormulaShift >> checkArrayOf: aCell movesTo: anArea [
	"An area that goes to the end of the sheet goes there afterwards too. So an array would get a cell more or lose one."

	| area |
	area := aCell formulaObject area.
	(area numberOfRows = anArea numberOfRows and: [
			 area numberOfColumns = anArea numberOfColumns and: [
				 (anArea firstRow = area firstRow and: [ anArea firstColumn = area firstColumn ]) = ((self placeOf: aCell) = aCell reference) ] ])
		ifFalse: [ plan refuse: ('the array formula of {1} goes to the end of the sheet, and cannot move' format: { area }) ]
]

{ #category : 'private' }
XLSXCellFormulaShift >> is: aString of: aCell rightFor: cells texts: texts [
	"Whether copying the formula of the cell to the others gives them the texts that they need."

	| tokens start |
	tokens := XLSXFormulaScanner tokensOf: aString.
	start := self placeOf: aCell.
	cells
		with: texts
		do: [ :cell :text |
		(cell == aCell or: [ text = (self text: tokens from: start to: (self placeOf: cell)) ]) ifFalse: [ ^ false ] ].
	^ true
]

{ #category : 'testing' }
XLSXCellFormulaShift >> isConcerned [
	"Whether a formula of another sheet uses cells that move. Most sheets do not, and then their cells are not kept in memory."

	self isMoved ifTrue: [ ^ true ].
	sheet formulaCellsDo: [ :cell |
		(cell formulaObject tokensAt: cell reference) do: [ :each | (shift word: each ofCell: cell) == each ifFalse: [ ^ true ] ] ].
	^ false
]

{ #category : 'testing' }
XLSXCellFormulaShift >> isMoved [

	^ shift movesCellsOf: sheet
]

{ #category : 'accessing' }
XLSXCellFormulaShift >> placeOf: aCell [
	"Where the cell goes, or nil when it is lost."

	^ self isMoved
		  ifTrue: [ shift placeOfCell: aCell reference ]
		  ifFalse: [ aCell reference ]
]

{ #category : 'planning' }
XLSXCellFormulaShift >> planArrayOf: aCell [
	"An array formula or a data table keeps its size, because only Excel can fill another one."

	| formula text area |
	formula := aCell formulaObject.
	self isMoved ifFalse: [
			formula isDataTable ifTrue: [ ^ self ].
			text := self textOf: aCell.
			text = aCell formula ifTrue: [ ^ self ].
			self checkAreaOf: aCell.
			^ self take: (formula withText: text area: formula area) in: aCell ].
	formula isDataTable ifTrue: [
		plan refuse: ('the cell {1} holds a data table, which this library does not move' format: { aCell reference }) ].
	self checkAreaOf: aCell.
	(shift splits: formula area) ifTrue: [
			plan refuse: ('the {1} cross the array formula of {2}' format: {
						 shift axis nouns.
						 formula area }) ].
	area := (shift area: formula area) ifNil: [ ^ self ].
	self checkArrayOf: aCell movesTo: area.
	text := self textOf: aCell.
	(text = aCell formula and: [ area = formula area ]) ifFalse: [ self take: (formula withText: text area: area) in: aCell ]
]

{ #category : 'planning' }
XLSXCellFormulaShift >> planCell: aCell [

	| formula text |
	formula := aCell formulaObject.
	(formula isDataTable or: [ formula isArray ]) ifTrue: [ ^ self planArrayOf: aCell ].
	formula isShared ifTrue: [ ^ self addToItsGroup: aCell ].
	(self placeOf: aCell) ifNil: [ ^ self ].
	text := self textOf: aCell.
	text = aCell formula ifFalse: [ self take: (formula withText: text area: nil) in: aCell ]
]

{ #category : 'planning' }
XLSXCellFormulaShift >> planCells: cells sharing: aFormula [
	"The first cell that stays gives the text to the others, when the text is right for them."

	| kept first texts text |
	kept := cells select: [ :each | (self placeOf: each) isNotNil ].
	kept ifEmpty: [ ^ plan changeSheet: sheet with: [ sheet sharedFormulas remove: aFormula ] ].
	first := kept detect: [ :each | each formulaObject == aFormula ] ifNone: [ kept first ].
	texts := kept collect: [ :each | self textOf: each ].
	(kept size = cells size and: [
		 (kept allSatisfy: [ :each | (self placeOf: each) = each reference ]) and: [ texts = (kept collect: [ :each | each formula ]) ] ])
		ifTrue: [ ^ self ].
	text := texts at: (kept indexOf: first).
	(self
		 is: text
		 of: first
		 rightFor: kept
		 texts: texts)
		ifTrue: [
				self
					shareAgain: aFormula
					by: kept
					first: first
					text: text ]
		ifFalse: [
				plan changeSheet: sheet with: [
						kept with: texts do: [ :cell :each | cell takeFormula: (XLSXFormula text: each) ].
						sheet sharedFormulas remove: aFormula ] ]
]

{ #category : 'planning' }
XLSXCellFormulaShift >> run [

	self isConcerned ifFalse: [ ^ self ].
	sheet rows select: [ :each | each hasFormulas ] thenDo: [ :each | each cells ].
	sheet formulaCellsDo: [ :each | self planCell: each ].
	groups keysAndValuesDo: [ :formula :cells | self planCells: cells sharing: formula ]
]

{ #category : 'initialization' }
XLSXCellFormulaShift >> setPlan: aPlan sheet: aSheet [

	plan := aPlan.
	shift := plan shift.
	sheet := aSheet.
	groups := OrderedDictionary new
]

{ #category : 'planning' }
XLSXCellFormulaShift >> shareAgain: aFormula by: cells first: aCell text: aString [

	| places area formula |
	places := cells collect: [ :each | self placeOf: each ].
	area := places inject: places first asXLSXArea into: [ :sum :each | sum including: each ].
	formula := aFormula withText: aString area: area.
	formula
		setCell: (self placeOf: aCell);
		setExtent: area.
	plan changeSheet: sheet with: [
			aCell takeFormula: formula.
			sheet sharedFormulas replace: aFormula with: formula.
			cells do: [ :each | each == aCell ifFalse: [ each formulaObject setMaster: formula ] ] ]
]

{ #category : 'planning' }
XLSXCellFormulaShift >> take: aFormula in: aCell [
	"The cell changes only when all is planned."

	plan changeSheet: sheet with: [ aCell takeFormula: aFormula ]
]

{ #category : 'private' }
XLSXCellFormulaShift >> text: tokens from: aReference to: anotherReference [

	^ XLSXFormulaScanner textOf: (tokens collect: [ :each |
			   each movedByRows: anotherReference row - aReference row columns: anotherReference column - aReference column ])
]

{ #category : 'private' }
XLSXCellFormulaShift >> textOf: aCell [

	| old new |
	old := aCell formulaObject tokensAt: aCell reference.
	new := (shift textOf: old ofCell: aCell) ifNil: [
			       plan refuseFormula: aCell formula of: ('the cell {1} of the sheet {2}' format: {
						        aCell reference.
						        sheet name printString }) ].
	new size > XLSXFormula maximumSize ifTrue: [ plan checkSizeOf: new from: (XLSXFormulaScanner textOf: old) ].
	^ new
]
