"
I plan an edit that moves cells or changes how formulas name them. I look first at everything in the workbook that says where a cell is: formulas, names, tables, merged areas, comments, drawings, charts, rules and links. Something that cannot follow is the reason to refuse the edit. Until I run, nothing changes, so a workbook whose edit is refused can be used as before.

	plan := sheet planToInsertColumns: 1 before: 'C'.
	plan isPossible.	""false when something cannot follow""
	plan refusal.	""why, or nil""
	plan partNames.	""the parts whose places or names change""
	plan placeOf: 'C5'.	""where the cell goes""
	plan run

I look at the workbook again each time that I am asked, so I am right even after other edits.
"
Class {
	#name : 'XLSXShiftPlan',
	#superclass : 'Object',
	#instVars : [
		'shift',
		'workbook',
		'edits',
		'actions',
		'touched',
		'lastActions'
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
XLSXShiftPlan class >> knownTypes [
	"Parts that name no cell, or whose cells I change. Each string is a piece of a content type."

	^ #( 'worksheet+xml' 'main+xml' 'sharedStrings+xml' 'styles+xml' 'theme' 'calcChain+xml' 'table+xml' 'tableSingleCells+xml'
	     'comments+xml' 'person+xml' 'drawing' 'chart' 'controlproperties+xml' 'connections+xml' 'pivot' 'externalLink+xml'
	     'properties+xml' 'package.relationships+xml' 'queryTable+xml' 'slicer' 'timeline' )
]

{ #category : 'accessing' }
XLSXShiftPlan class >> unknownTypes [
	"Parts with places of cells that this library does not change."

	^ {
		  ('volatileDependencies' -> 'values that another program sends to its cells').
		  ('revisionHeaders' -> 'the history of its changes').
		  ('macrosheet' -> 'a sheet of old macros') }
]

{ #category : 'accessing' }
XLSXShiftPlan >> allSheets [
	"The sheets that stay, with those that hold a chart or a dialog and no cells."

	^ workbook allSheets
]

{ #category : 'planning' }
XLSXShiftPlan >> changeSheet: aSheet with: aBlock [
	"Evaluate the block when all is planned. It changes the formulas of the sheet."

	touched add: aSheet.
	actions add: aBlock
]

{ #category : 'planning' }
XLSXShiftPlan >> checkParts [

	self unknownTypes do: [ :each |
			(workbook package partsWithType: each key) ifNotEmpty: [
				self refuse: ('the workbook holds {1}, which this library cannot change' format: { each value }) ] ].
	(workbook sheets anySatisfy: [ :each | each rowSource isNotNil ]) ifTrue: [
		self refuse: 'the rows of a sheet are made when the workbook is written, and their formulas cannot follow' ].
	self checkUnknownParts
]

{ #category : 'planning' }
XLSXShiftPlan >> checkRelations [

	shift sheet part relationships do: [ :each |
			(self class knownRelations includes: each type) ifFalse: [
				self refuse: ('the sheet has a part of the type {1}, which this library does not know' format: { each type printString }) ] ]
]

{ #category : 'planning' }
XLSXShiftPlan >> checkRoom [

	shift axis checkRoomFor: shift in: self
]

{ #category : 'planning' }
XLSXShiftPlan >> checkRoomForColumns [
	"An empty cell counts when it has a style, as in Excel. A table counts even without cells, since each of its columns gets a name."

	shift sheet rows do: [ :row |
			(shift pushesOut: row lastColumn) ifTrue: [
				self refuse: ('the cell {1} would leave the sheet' format: { (XLSXReference row: row number column: row lastColumn) }) ] ].
	shift sheet tables do: [ :each |
			(shift pushesOut: each area lastColumn) ifTrue: [
				self refuse: ('the table {1} would leave the sheet' format: { each name printString }) ] ]
]

{ #category : 'planning' }
XLSXShiftPlan >> checkRoomForRows [

	| rows |
	rows := shift sheet rows.
	(rows isNotEmpty and: [ shift pushesOut: rows last number ]) ifTrue: [
		self refuse: ('the last row of the sheet, {1}, would leave it' format: { rows last number }) ]
]

{ #category : 'private' }
XLSXShiftPlan >> checkSizeOf: aString from: anotherString [
	"The name of a sheet or a number with more digits makes a formula longer. Excel does not open a workbook with one that is too long."

	(aString size > XLSXFormula maximumSize and: [ anotherString size <= XLSXFormula maximumSize ]) ifTrue: [
			self refuse: ('the formula {1} would have more than {2} characters' format: {
						 (anotherString truncateWithElipsisTo: 80) printString.
						 XLSXFormula maximumSize }) ]
]

{ #category : 'planning' }
XLSXShiftPlan >> checkUnknownParts [
	"A part that I do not know may name the sheet before an exclamation mark, as a formula does."

	| name |
	name := XLSXXMLWriter escapedAttribute: shift sheet name.
	workbook package parts do: [ :part |
			| type |
			type := part contentType ifNil: [ '' ].
			((type endsWith: 'xml') and: [ (self class knownTypes anySatisfy: [ :each | type includesSubstring: each ]) not ]) ifTrue: [
					| text |
					text := self textOf: part.
					({
						 (name , '!').
						 ((name copyReplaceAll: '''' with: '''''') , '''!') } anySatisfy: [ :each |
						 text includesSubstring: each caseSensitive: false ]) ifTrue: [
						self refuse: ('the part {1} names the sheet, and this library does not know what it means' format: { part name }) ] ] ]
]

{ #category : 'planning' }
XLSXShiftPlan >> checkWorkbook [

	self
		checkParts;
		checkRelations
]

{ #category : 'planning' }
XLSXShiftPlan >> edit: aDocument with: aBlock [

	(edits at: aDocument ifAbsentPut: [ OrderedCollection new ]) add: aBlock
]

{ #category : 'initialization' }
XLSXShiftPlan >> forgetEdits [

	edits := IdentityDictionary new.
	actions := OrderedCollection new.
	lastActions := OrderedCollection new.
	touched := IdentitySet new
]

{ #category : 'testing' }
XLSXShiftPlan >> givesDataTo: aTable [
	"Whether the table gets rows. With one more, its blank row is no longer the only place for the first record."

	^ shift splits: aTable area
]

{ #category : 'testing' }
XLSXShiftPlan >> isPossible [

	^ self refusal isNil
]

{ #category : 'planning' }
XLSXShiftPlan >> nameElements [

	^ workbook document root elementsAt: #definedNames named: #definedName
]

{ #category : 'private' }
XLSXShiftPlan >> namesOfPartsToChange [
	"Those that change even when nothing else names a cell of the sheet."

	^ { shift sheet part name }
]

{ #category : 'planning' }
XLSXShiftPlan >> oldDrawingOf: aPart [
	"Some programs write these drawings in a way that is no XML."

	^ [ aPart document ]
		  on: XLSXFormatError
		  do: [
		  self refuse: ('the comments or the controls of the sheet have drawings that cannot be read in {1}' format: { aPart name }) ]
]

{ #category : 'accessing' }
XLSXShiftPlan >> partNames [
	"The parts that the edit writes again so that all that names a cell follows. A sheet that only loses results is not in the list. An error is signaled when the edit is not possible."

	| names |
	self plan.
	names := edits keys collect: [ :each | each source ] as: Set.
	names
		addAll: (touched collect: [ :each | each part name ]);
		addAll: self namesOfPartsToChange.
	^ names sorted
]

{ #category : 'planning' }
XLSXShiftPlan >> partsWithType: aString do: aBlock [

	(workbook package partsWithType: aString) do: aBlock
]

{ #category : 'running' }
XLSXShiftPlan >> perform [

	workbook updateResults.
	shift applyBefore: workbook.
	touched do: [ :each | each beChanged ].
	edits keysAndValuesDo: [ :document :blocks | document edit: [ blocks do: [ :each | each value ] ] ].
	actions do: [ :each | each value ].
	self performShift.
	lastActions do: [ :each | each value ].
	shift applyAfter: workbook
]

{ #category : 'planning' }
XLSXShiftPlan >> performLast: aBlock [
	"Evaluate the block when the cells are at their new places."

	lastActions add: aBlock
]

{ #category : 'running' }
XLSXShiftPlan >> performShift [

	shift moveCells.
	workbook
		forgetDependencies;
		removeCalculationChain
]

{ #category : 'private' }
XLSXShiftPlan >> pivotSourceFrom: anArea [

	| area |
	area := shift area: anArea.
	(area isNil or: [ area numberOfColumns < anArea numberOfColumns ]) ifTrue: [
		self refuse: ('a pivot table counts the cells {1}' format: { anArea }) ].
	^ area
]

{ #category : 'accessing' }
XLSXShiftPlan >> placeOf: anObject [
	"Where a cell or an area of the sheet goes, such as 'B2' or 'A1:C9', or nil when nothing stays of it."

	^ shift area: (XLSXArea from: anObject)
]

{ #category : 'planning' }
XLSXShiftPlan >> plan [
	"Look at everything and note the edits. Nothing changes."

	self
		forgetEdits;
		checkWorkbook;
		checkRoom;
		planSheets;
		planNames;
		planRelatedParts;
		planAllParts
]

{ #category : 'planning' }
XLSXShiftPlan >> planAllParts [
	"The parts whose places have the name of a sheet, so they can be anywhere in the workbook."

	#( 'drawingml.chart+xml' 'ms-office.chartex+xml' ) do: [ :type | self partsWithType: type do: [ :part | self planChart: part ] ].
	self
		partsWithType: 'drawingml.chartshapes+xml' do: [ :part | self planAttributes: #( textlink ) of: part sheet: nil ];
		partsWithType: 'spreadsheetml.connections+xml' do: [ :part | self planAttributes: #( cell ) of: part sheet: nil ];
		partsWithType: 'pivotCacheDefinition+xml' do: [ :part | self planPivotCache: part document ];
		partsWithType: 'package.relationships+xml' do: [ :part | self planLinksIn: part document ].
	self allSheets do: [ :each | self planShapesOf: each ].
	self sheets
		reject: [ :each | shift movesCellsOf: each ]
		thenDo: [ :sheet |
		sheet tables do: [ :table | (XLSXMarkupShift plan: self document: table part document sheet: sheet) planPart ] ]
]

{ #category : 'planning' }
XLSXShiftPlan >> planAttributes: names of: aPart sheet: aSheet [
	"The sheet is the one that a formula means when it names none."

	| document |
	document := aPart document.
	document root withAllElementsDo: [ :element |
			names do: [ :each |
					self
						planFormulaAt: each
						of: element
						place: 'a shape or a control'
						sheet: aSheet
						in: document ] ]
]

{ #category : 'planning' }
XLSXShiftPlan >> planChart: aPart [
	"An element with a formula has the name f in all versions of the format, and sqref for the series that a filter hides. The numbers that the chart keeps stay as they are: Excel reads them again."

	| document |
	document := aPart document.
	document root withAllElementsDo: [ :each |
			(#( f sqref ) includes: each name) ifTrue: [ self planFormula: each of: 'a chart' in: document ].
			each name == #pivotSource ifTrue: [
				(each elementNamed: #name) ifNotNil: [ :name | self setText: (shift pivotTableNamed: name text) of: name in: document ] ] ]
]

{ #category : 'planning' }
XLSXShiftPlan >> planColumnsOfTable: aTable [

	(XLSXTableShift plan: self table: aTable) run
]

{ #category : 'planning' }
XLSXShiftPlan >> planFormula: anElement of: aPlace in: aDocument [
	"The element holds a formula that names its sheets."

	self
		planFormula: anElement
		of: aPlace
		sheet: nil
		in: aDocument
]

{ #category : 'planning' }
XLSXShiftPlan >> planFormula: anElement of: aPlace sheet: aSheet in: aDocument [
	"The sheet is the one that the formula means when it names none."

	| text |
	anElement text ifEmpty: [ ^ self ].
	text := (shift formula: anElement text in: aSheet) ifNil: [ self refuseFormula: anElement text of: aPlace ].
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
XLSXShiftPlan >> planLinksIn: aDocument [
	"A picture leads to a place of the workbook with a relationship, whose target begins with a number sign."

	aDocument root elements do: [ :each |
			| target |
			target := each attributeAt: #Target ifAbsent: [ '' ].
			(target beginsWith: '#') ifTrue: [
					| old new |
					old := [ target allButFirst urlDecoded ]
						       on: Error
						       do: [ target allButFirst ].
					new := shift linkTo: old.
					new = old ifFalse: [
							self
								set: #Target
								of: each
								to: '#' , new asXLSXLinkTarget
								in: aDocument ] ] ]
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
		select: [ :each | each isReference and: [ shift dependsOnItsUser: each ] ]
		thenDo: [ :each |
				self refuse: ('the name {1} means {2}. Without a dollar sign before the {3}, its cells depend on where it is used' format: {
							 name printString.
							 each text.
							 shift axis noun }) ]
]

{ #category : 'planning' }
XLSXShiftPlan >> planNames [

	self nameElements do: [ :each | self planName: each ]
]

{ #category : 'planning' }
XLSXShiftPlan >> planOldFormulasOf: aPart in: aSheet [
	"The drawings stay where they are. Those that cannot be read stay as they are, unless they have a formula."

	| document |
	document := [ aPart document ]
		            on: XLSXFormatError
		            do: [
				            ^ ((self textOf: aPart) includesSubstring: ':Fmla') ifTrue: [
					              self refuse: ('the controls of a sheet cannot be read in {1}, and they have formulas' format: { aPart name }) ] ].
	(XLSXDrawingShift plan: self document: document) planOldFormulasIn: document root of: aSheet
]

{ #category : 'planning' }
XLSXShiftPlan >> planPivotCache: aDocument [
	"The cells that a pivot table counts. Each column of its source has a name in the pivot table."

	aDocument root withAllElementsDo: [ :each |
			((#( worksheetSource rangeSet ) includes: each name) and: [
				 (each prefixedAttributeAt: #id) isNil and: [ shift sheet isNamed: (each attributeAt: #sheet ifAbsent: [ '' ]) ] ]) ifTrue: [
					(XLSXArea from: (each attributeAt: #ref ifAbsent: [ '' ]) ifInvalid: [ nil ]) ifNotNil: [ :area |
							self
								set: #ref
								of: each
								to: (self pivotSourceFrom: area)
								in: aDocument ].
					self
						set: #sheet
						of: each
						to: (shift nameOfSheet: (each attributeAt: #sheet))
						in: aDocument ] ]
]

{ #category : 'planning' }
XLSXShiftPlan >> planPivotTable: aDocument [
	"The report cannot grow or shrink, because only Excel computes it."

	| location area whole |
	location := aDocument root elementNamed: #location.
	location ifNil: [ ^ self ].
	area := XLSXArea from: (location attributeAt: #ref ifAbsent: [ '' ]) ifInvalid: [ ^ self ].
	whole := shift axis wholeOfReport: location area: area.
	((shift splits: whole) or: [ (shift area: whole) isNil ]) ifTrue: [
			self refuse: ('the {1} cross the pivot table at {2}' format: {
						 shift axis nouns.
						 whole }) ].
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
XLSXShiftPlan >> planRowsOfTable: aTable [
	"The headers and the totals stay, with one row of data at least."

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
			(each key < each value and: [ (shift placeOf: each key) isNil ]) ifTrue: [
					self refuse: ('the row {1} holds the headers or the totals of the table {2}' format: {
								 each key.
								 aTable name printString }) ] ].
	(first <= last and: [ (shift placesFrom: first to: last) isNil ]) ifTrue: [
		self refuse: ('the table {1} would have no rows left' format: { aTable name printString }) ].
	(aTable showsBlankRow and: [ self givesDataTo: aTable ]) ifTrue: [
		self edit: aTable part document with: [ aTable forgetBlankRow ] ]
]

{ #category : 'planning' }
XLSXShiftPlan >> planShapesOf: aSheet [
	"The shapes and the controls that show or change a cell. Those of a sheet whose cells move are planned with their places."

	aSheet relationship ifNil: [ ^ self ].
	aSheet relationship part ifNil: [ ^ self ].
	aSheet part relationships do: [ :each |
			each part ifNotNil: [ :part |
					each type = 'drawing' ifTrue: [ self planAttributes: #( textlink cellRange ) of: part sheet: aSheet ].
					each type = 'ctrlProp' ifTrue: [
						self planAttributes: #( fmlaLink fmlaRange fmlaGroup fmlaTxbx fmlaPict fmlaMacro ) of: part sheet: aSheet ].
					(each type = 'vmlDrawing' and: [ (shift movesCellsOf: aSheet) not ]) ifTrue: [ self planOldFormulasOf: part in: aSheet ] ] ]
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

	shift axis planTable: aTable in: self.
	(XLSXMarkupShift plan: self document: aTable part document sheet: shift sheet) planPart
]

{ #category : 'accessing' }
XLSXShiftPlan >> refusal [
	"The message of the error that the edit would end with, or nil when it is possible."

	^ [
		  self plan.
		  nil ]
		  on: XLSXError
		  do: [ :error | error return: error messageText ]
]

{ #category : 'errors' }
XLSXShiftPlan >> refuse: aReason [

	XLSXEditError signal: ('{1}: {2}.' format: {
				 shift refusal.
				 aReason })
]

{ #category : 'errors' }
XLSXShiftPlan >> refuseFormula: aString of: aPlace [

	shift refuseFormula: (aString truncateWithElipsisTo: 80) printString of: aPlace in: self
]

{ #category : 'planning' }
XLSXShiftPlan >> relatedPartsOfType: aString do: aBlock [

	(shift sheet part relationships ofType: aString) do: [ :each | each part ifNotNil: [ :part | aBlock value: part ] ]
]

{ #category : 'running' }
XLSXShiftPlan >> run [
	"Make the edit. An error is signaled, and nothing changes, when something cannot follow."

	self
		plan;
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
	self forgetEdits
]

{ #category : 'planning' }
XLSXShiftPlan >> setText: aString of: anElement in: aDocument [

	anElement text = aString ifTrue: [ ^ self ].
	self checkSizeOf: aString from: anElement text.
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

{ #category : 'planning' }
XLSXShiftPlan >> textOf: aPart [
	"What cannot be read is no XML, whatever its type says."

	^ [ (XLSXXMLScanner utf8From: aPart contents) utf8Decoded ]
		  on: Error
		  do: [ '' ]
]

{ #category : 'accessing' }
XLSXShiftPlan >> unknownTypes [

	^ self class unknownTypes
]
