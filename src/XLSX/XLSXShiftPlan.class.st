"
I move everything in a workbook that says where a row is: formulas, names, tables, merged areas, comments, drawings, charts, rules and links. I look at everything first and refuse the change when something would break. Only then do I edit, so a refused change changes nothing.

	(XLSXShiftPlan for: (XLSXRowInsertion sheet: sheet first: 5 count: 2)) run
"
Class {
	#name : 'XLSXShiftPlan',
	#superclass : 'Object',
	#instVars : [
		'shift',
		'workbook',
		'edits',
		'actions',
		'touched'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'instance creation' }
XLSXShiftPlan class >> for: aShift [

	^ self new setShift: aShift
]

{ #category : 'accessing' }
XLSXShiftPlan class >> knownRelations [
	"What a sheet may lead to. I know for each of them whether it says where cells are."

	^ #( 'printerSettings' 'drawing' 'vmlDrawing' 'comments' 'threadedComment' 'hyperlink' 'table' 'tableSingleCells'
	     'pivotTable' 'customProperty' 'oleObject' 'package' 'image' 'ctrlProp' 'control' 'slicer' 'timeline' 'queryTable' )
]

{ #category : 'accessing' }
XLSXShiftPlan class >> unknownTypes [
	"Parts with places of cells that this library does not change."

	^ {
		  ('volatileDependencies' -> 'values that another program sends to its cells').
		  ('revisionHeaders' -> 'the history of its changes').
		  ('macrosheet' -> 'a sheet of old macros') }
]

{ #category : 'planning' }
XLSXShiftPlan >> checkParts [

	self class unknownTypes do: [ :each |
			(workbook package partsWithType: each key) ifNotEmpty: [
				self refuse: ('the workbook holds {1}, which this library cannot change' format: { each value }) ] ].
	(workbook sheets anySatisfy: [ :each | each rowSource isNotNil ]) ifTrue: [
		self refuse: 'the rows of a sheet are made when the workbook is written, and their formulas cannot follow' ].
	shift sheet part relationships do: [ :each |
			(self class knownRelations includes: each type) ifFalse: [
				self refuse: ('the sheet has a part of the type {1}, which this library does not know' format: { each type printString }) ] ]
]

{ #category : 'planning' }
XLSXShiftPlan >> edit: aDocument with: aBlock [

	(edits at: aDocument ifAbsentPut: [ OrderedCollection new ]) add: aBlock
]

{ #category : 'planning' }
XLSXShiftPlan >> nameElements [

	^ workbook document root elementsAt: #definedNames named: #definedName
]

{ #category : 'planning' }
XLSXShiftPlan >> oldDrawingOf: aPart [
	"Some programs write these drawings in a way that is no XML."

	^ [ aPart document ]
		  on: XLSXFormatError
		  do: [
		  self refuse: ('the comments or the controls of the sheet have drawings that cannot be read in {1}' format: { aPart name }) ]
]

{ #category : 'planning' }
XLSXShiftPlan >> partsWithType: aString do: aBlock [

	(workbook package partsWithType: aString) do: aBlock
]

{ #category : 'editing' }
XLSXShiftPlan >> perform [

	workbook updateResults.
	shift applyBefore: workbook.
	touched do: [ :each | each beChanged ].
	edits keysAndValuesDo: [ :document :blocks | document edit: [ blocks do: [ :each | each value ] ] ].
	actions do: [ :each | each value ].
	shift sheet shiftRows: shift.
	workbook
		forgetDependencies;
		removeCalculationChain.
	shift applyAfter: workbook
]

{ #category : 'planning' }
XLSXShiftPlan >> performLater: aBlock [

	actions add: aBlock
]

{ #category : 'planning' }
XLSXShiftPlan >> planAllParts [
	"The parts whose places have the name of a sheet, so they can be anywhere in the workbook."

	#( 'drawingml.chart+xml' 'ms-office.chartex+xml' ) do: [ :type | self partsWithType: type do: [ :part | self planChart: part ] ].
	#( 'officedocument.drawing+xml' 'drawingml.chartshapes+xml' ) do: [ :type |
		self partsWithType: type do: [ :part | self planAttributes: #( textlink ) of: part ] ].
	self
		partsWithType: 'controlproperties+xml'
		do: [ :part | self planAttributes: #( fmlaLink fmlaRange fmlaGroup fmlaTxbx fmlaPict fmlaMacro ) of: part ];
		partsWithType: 'spreadsheetml.connections+xml' do: [ :part | self planAttributes: #( cell ) of: part ];
		partsWithType: 'pivotCacheDefinition+xml' do: [ :part | self planPivotCache: part document ].
	self sheets reject: [ :each | each == shift sheet ] thenDo: [ :sheet |
			sheet tables do: [ :table | (XLSXMarkupShift plan: self document: table part document sheet: sheet) planPart ].
			(sheet part relationships ofType: 'vmlDrawing') do: [ :each | self planOldFormulasOf: each part ] ]
]

{ #category : 'planning' }
XLSXShiftPlan >> planAttributes: names of: aPart [

	| document |
	document := aPart document.
	document root withAllElementsDo: [ :element |
			names do: [ :each |
					self
						planFormulaAt: each
						of: element
						place: 'a shape or a control'
						sheet: nil
						in: document ] ]
]

{ #category : 'planning' }
XLSXShiftPlan >> planChart: aPart [
	"An element with a formula has the name f in all versions of the format, and sqref for the series that a filter hides. The numbers that the chart keeps stay as they are: Excel reads them again."

	| document |
	document := aPart document.
	document root withAllElementsDo: [ :each |
		(#( f sqref ) includes: each name) ifTrue: [ self planFormula: each of: 'a chart' in: document ] ]
]

{ #category : 'planning' }
XLSXShiftPlan >> planFormula: anElement of: aPlace in: aDocument [
	"The element holds a formula that names its sheets."

	| text |
	anElement text ifEmpty: [ ^ self ].
	text := (shift formula: anElement text in: nil) ifNil: [ self refuseFormula: anElement text of: aPlace ].
	self setText: text of: anElement in: aDocument
]

{ #category : 'planning' }
XLSXShiftPlan >> planFormulaAt: aSymbol of: anElement place: aPlace sheet: aSheet in: aDocument [
	"The same for a formula in an attribute, which may be absent. A formula of a control in a sheet needs no name of a sheet."

	| old text |
	old := (anElement attributeAt: aSymbol) ifNil: [ ^ self ].
	text := (shift formula: old in: aSheet) ifNil: [ self refuseFormula: old of: aPlace ].
	self
		set: aSymbol
		of: anElement
		to: text
		in: aDocument
]

{ #category : 'planning' }
XLSXShiftPlan >> planMarkupOf: aPart [

	(XLSXMarkupShift plan: self document: aPart document sheet: shift sheet) planPart
]

{ #category : 'planning' }
XLSXShiftPlan >> planName: anElement [
	"A name without a dollar sign means other cells for each cell that uses it. The names that Excel gives itself are areas, whatever their signs."

	| name |
	name := anElement attributeAt: #name ifAbsent: [ '' ].
	self planFormula: anElement of: ('the name {1}' format: { name printString }) in: workbook document.
	((name beginsWith: '_xlnm.') or: [ (shift formula: anElement text in: nil) = anElement text ]) ifTrue: [ ^ self ].
	(XLSXFormulaScanner tokensOf: anElement text)
		select: [ :each | each isReference and: [ each hasRelativeRow and: [ shift moves: each in: nil ] ] ]
		thenDo: [ :each |
				self refuse: ('the name {1} means {2}. Without a dollar sign before the row, its cells depend on where it is used' format: {
							 name printString.
							 each text }) ]
]

{ #category : 'planning' }
XLSXShiftPlan >> planNames [

	self nameElements do: [ :each | self planName: each ]
]

{ #category : 'planning' }
XLSXShiftPlan >> planOldFormulasOf: aPart [
	"The drawings of another sheet stay where they are. Those that cannot be read stay as they are."

	| document |
	aPart ifNil: [ ^ self ].
	document := [ aPart document ]
		            on: XLSXFormatError
		            do: [ ^ self ].
	(XLSXDrawingShift plan: self document: document) planOldFormulasIn: document root
]

{ #category : 'planning' }
XLSXShiftPlan >> planPivotCache: aDocument [
	"The cells that a pivot table counts."

	aDocument root withAllElementsDo: [ :each |
			| area |
			((#( worksheetSource rangeSet ) includes: each name) and: [
				 (each prefixedAttributeAt: #id) isNil and: [ (each attributeAt: #sheet ifAbsent: [ '' ]) sameAs: shift sheet name ] ])
				ifTrue: [
						area := XLSXArea from: (each attributeAt: #ref ifAbsent: [ '' ]) ifInvalid: [ nil ].
						area ifNotNil: [
								area := (shift area: area) ifNil: [ self refuse: ('a pivot table counts the cells {1}' format: { area }) ].
								self
									set: #ref
									of: each
									to: area
									in: aDocument ] ] ]
]

{ #category : 'planning' }
XLSXShiftPlan >> planPivotTable: aDocument [
	"The report cannot grow or shrink, because only Excel computes it. The filters of the page are above its area."

	| location area pages whole |
	location := aDocument root elementNamed: #location.
	location ifNil: [ ^ self ].
	area := XLSXArea from: (location attributeAt: #ref ifAbsent: [ '' ]) ifInvalid: [ ^ self ].
	pages := location integerAt: #rowPageCount ifAbsent: [ 0 ].
	whole := pages = 0
		         ifTrue: [ area ]
		         ifFalse: [ area withRowsFrom: (area firstRow - pages - 1 max: 1) to: area lastRow ].
	((shift splits: whole) or: [ (shift area: whole) isNil ]) ifTrue: [
		self refuse: ('the rows cross the pivot table at {1}' format: { whole }) ].
	self
		set: #ref
		of: location
		to: (shift area: area)
		in: aDocument
]

{ #category : 'planning' }
XLSXShiftPlan >> planRelatedParts [
	"The parts of the sheet whose places have no name of a sheet, since they can only be on this one."

	self
		relatedPartsOfType: 'comments' do: [ :part | self planMarkupOf: part ];
		relatedPartsOfType: 'threadedComment' do: [ :part | self planMarkupOf: part ];
		relatedPartsOfType: 'tableSingleCells' do: [ :part | self planMarkupOf: part ];
		relatedPartsOfType: 'pivotTable' do: [ :part | self planPivotTable: part document ];
		relatedPartsOfType: 'drawing' do: [ :part | (XLSXDrawingShift plan: self document: part document) planDrawing ];
		relatedPartsOfType: 'vmlDrawing'
		do: [ :part | (XLSXDrawingShift plan: self document: (self oldDrawingOf: part)) planOldDrawing ].
	shift sheet tables do: [ :each | self planTable: each ]
]

{ #category : 'planning' }
XLSXShiftPlan >> planSheets [

	self sheets do: [ :each |
			| wasLoaded count |
			wasLoaded := each isLoaded.
			count := edits size + actions size.
			(XLSXMarkupShift plan: self document: each frame sheet: each) planSheet.
			(edits includesKey: each frame) ifTrue: [ touched add: each ].
			(XLSXCellFormulaShift plan: self sheet: each) run.
			(wasLoaded or: [ each == shift sheet or: [ edits size + actions size > count ] ]) ifFalse: [ each forgetRows ] ]
]

{ #category : 'planning' }
XLSXShiftPlan >> planTable: aTable [

	| area first last |
	area := aTable area.
	first := area firstRow + (aTable hasHeaders
		          ifTrue: [ 1 ]
		          ifFalse: [ 0 ]).
	last := area lastRow - (aTable hasTotals
		         ifTrue: [ 1 ]
		         ifFalse: [ 0 ]).
	{
		(area firstRow -> first).
		(last + 1 -> (area lastRow + 1)) } do: [ :each |
			(each key < each value and: [ (shift row: each key) isNil ]) ifTrue: [
					self refuse: ('the row {1} holds the headers or the totals of the table {2}' format: {
								 each key.
								 aTable name printString }) ] ].
	(first <= last and: [ (shift rowsFrom: first to: last) isNil ]) ifTrue: [
		self refuse: ('the table {1} would have no rows left' format: { aTable name printString }) ].
	(XLSXMarkupShift plan: self document: aTable part document sheet: shift sheet) planPart
]

{ #category : 'errors' }
XLSXShiftPlan >> refuse: aReason [

	XLSXEditError signal: ('{1}: {2}.' format: {
				 shift refusal.
				 aReason })
]

{ #category : 'errors' }
XLSXShiftPlan >> refuseFormula: aString of: aPlace [

	self refuse: ('the formula {1} of {2} cannot follow, because cells that it uses are lost or do not move together' format: {
				 (aString truncateWithElipsisTo: 80) printString.
				 aPlace })
]

{ #category : 'planning' }
XLSXShiftPlan >> relatedPartsOfType: aString do: aBlock [

	(shift sheet part relationships ofType: aString) do: [ :each | each part ifNotNil: [ :part | aBlock value: part ] ]
]

{ #category : 'editing' }
XLSXShiftPlan >> run [

	self
		checkParts;
		planSheets;
		planNames;
		planRelatedParts;
		planAllParts;
		perform
]

{ #category : 'planning' }
XLSXShiftPlan >> set: aSymbol of: anElement to: anObject in: aDocument [
	"Plan another value for the attribute, unless it stays the same."

	(anElement attributeAt: aSymbol) = anObject asString ifTrue: [ ^ self ].
	self edit: aDocument with: [ aDocument setAttribute: aSymbol of: anElement to: anObject ]
]

{ #category : 'initialization' }
XLSXShiftPlan >> setShift: aShift [

	shift := aShift.
	workbook := shift sheet workbook.
	edits := IdentityDictionary new.
	actions := OrderedCollection new.
	touched := OrderedCollection new
]

{ #category : 'planning' }
XLSXShiftPlan >> setText: aString of: anElement in: aDocument [

	anElement text = aString ifTrue: [ ^ self ].
	self edit: aDocument with: [ aDocument setText: aString of: anElement ]
]

{ #category : 'accessing' }
XLSXShiftPlan >> sheets [
	"Those whose formulas may use the cells that move."

	^ workbook sheets
]

{ #category : 'accessing' }
XLSXShiftPlan >> shift [

	^ shift
]
