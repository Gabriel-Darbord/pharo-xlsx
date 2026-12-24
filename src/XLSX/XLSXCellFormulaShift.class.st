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
		(cell formulaObject tokensAt: cell reference) do: [ :each | (each shiftedBy: shift in: sheet) == each ifFalse: [ ^ true ] ] ].
	^ false
]

{ #category : 'testing' }
XLSXCellFormulaShift >> isMoved [

	^ sheet == shift sheet
]

{ #category : 'private' }
XLSXCellFormulaShift >> placeOf: aCell [
	"Where the cell goes, or nil when it is lost."

	self isMoved ifFalse: [ ^ aCell reference ].
	^ (shift row: aCell row number) ifNotNil: [ :row | XLSXReference row: row column: aCell column ]
]

{ #category : 'planning' }
XLSXCellFormulaShift >> planArrayOf: aCell [
	"An array formula or a data table keeps its size, because only Excel can fill another one."

	| formula text area |
	formula := aCell formulaObject.
	self isMoved ifFalse: [
			formula isDataTable ifTrue: [ ^ self ].
			text := self textOf: aCell.
			text = aCell formula ifFalse: [ plan performLater: [ aCell takeFormula: (formula withText: text area: formula area) ] ].
			^ self ].
	formula isDataTable ifTrue: [
		plan refuse: ('the cell {1} holds a data table, which this library does not move' format: { aCell reference }) ].
	(shift splits: formula area) ifTrue: [ plan refuse: ('the rows cross the array formula of {1}' format: { formula area }) ].
	area := (shift area: formula area) ifNil: [ ^ self ].
	text := self textOf: aCell.
	(text = aCell formula and: [ area = formula area ]) ifFalse: [
		plan performLater: [ aCell takeFormula: (formula withText: text area: area) ] ]
]

{ #category : 'planning' }
XLSXCellFormulaShift >> planCell: aCell [

	| formula text |
	formula := aCell formulaObject.
	(formula isDataTable or: [ formula isArray and: [ formula area isNotNil ] ]) ifTrue: [ ^ self planArrayOf: aCell ].
	formula isShared ifTrue: [ ^ self addToItsGroup: aCell ].
	(self placeOf: aCell) ifNil: [ ^ self ].
	text := self textOf: aCell.
	text = aCell formula ifFalse: [ plan performLater: [ aCell takeFormula: (formula withText: text area: nil) ] ]
]

{ #category : 'planning' }
XLSXCellFormulaShift >> planCells: cells sharing: aFormula [
	"The first cell that stays gives the text to the others, when the text is right for them."

	| kept first texts text |
	kept := cells select: [ :each | (self placeOf: each) isNotNil ].
	kept ifEmpty: [ ^ plan performLater: [ sheet sharedFormulas removeKey: aFormula sharedIndex ifAbsent: [ ] ] ].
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
				plan performLater: [
						kept with: texts do: [ :cell :each | cell takeFormula: (XLSXFormula text: each) ].
						sheet sharedFormulas removeKey: aFormula sharedIndex ifAbsent: [ ] ] ]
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
	plan performLater: [
			aCell takeFormula: formula.
			sheet sharedFormulas at: aFormula sharedIndex put: formula.
			cells do: [ :each | each == aCell ifFalse: [ each formulaObject setMaster: formula ] ] ]
]

{ #category : 'private' }
XLSXCellFormulaShift >> text: tokens from: aReference to: anotherReference [

	^ XLSXFormulaScanner textOf: (tokens collect: [ :each |
			   each movedByRows: anotherReference row - aReference row columns: anotherReference column - aReference column ])
]

{ #category : 'private' }
XLSXCellFormulaShift >> textOf: aCell [

	^ (shift textOf: (aCell formulaObject tokensAt: aCell reference) in: sheet) ifNil: [
			  plan refuseFormula: aCell formula of: ('the cell {1} of the sheet {2}' format: {
						   aCell reference.
						   sheet name printString }) ]
]
