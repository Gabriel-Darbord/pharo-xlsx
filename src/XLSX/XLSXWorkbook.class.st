"
I am an Excel workbook. I read it, edit it without losing what the edit does not touch, and write it.

	workbook := XLSXWorkbook fromFile: 'report.xlsx' asFileReference.
	(workbook sheetNamed: 'Sales') at: 'B2'.
	workbook sheets first rowsDo: [ :row | Transcript show: row values printString; cr ]

A sheet is read when it is asked for. An error in a sheet does not stop the reading of the others.
"
Class {
	#name : 'XLSXWorkbook',
	#superclass : 'Object',
	#instVars : [
		'package',
		'part',
		'sheets',
		'sharedStrings',
		'styles',
		'calendar',
		'changedAreas',
		'dependencies',
		'needsCalculation',
		'formulasMoved',
		'orderChanged',
		'cellsWithoutResult',
		'hasOldResults',
		'toggledRows',
		'addedSheets'
	],
	#category : 'XLSX-Model',
	#package : 'XLSX',
	#tag : 'Model'
}

{ #category : 'instance creation' }
XLSXWorkbook class >> fromBytes: aByteArray [

	^ self fromBytes: aByteArray limits: XLSXLimits new
]

{ #category : 'instance creation' }
XLSXWorkbook class >> fromBytes: aByteArray limits: aLimits [
	"The limits protect the image from a file made to fill its memory."

	^ self on: (XLSXPackage fromBytes: aByteArray limits: aLimits)
]

{ #category : 'instance creation' }
XLSXWorkbook class >> fromFile: aFileReference [

	^ self fromFile: aFileReference limits: XLSXLimits new
]

{ #category : 'instance creation' }
XLSXWorkbook class >> fromFile: aFileReference limits: aLimits [

	^ self fromBytes: (aFileReference asFileReference binaryReadStreamDo: [ :stream | stream upToEnd ]) limits: aLimits
]

{ #category : 'instance creation' }
XLSXWorkbook class >> new [
	"A workbook without sheets, which needs one before it is written."

	| workbook |
	workbook := self on: XLSXPackage newWorkbook.
	workbook styles createPart.
	^ workbook
]

{ #category : 'instance creation' }
XLSXWorkbook class >> on: aPackage [

	^ self basicNew
		  initialize;
		  setPackage: aPackage
]

{ #category : 'editing' }
XLSXWorkbook >> addSheetNamed: aString [
	"Add an empty sheet after the others, and answer it."

	| target partName id sheet |
	self checkSheetName: aString.
	partName := package unusedNameLike: part folder , 'worksheets/sheet{1}.xml'.
	package
		addPartNamed: partName
		contentType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml'
		contents: ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?><worksheet xmlns="{1}"><sheetData/></worksheet>' format:
				 { self document root namespace }) utf8Encoded.
	target := partName allButFirst: part folder size.
	id := part relationships addType: 'worksheet' target: target.
	self document add: (self sheetElementNamed: aString relationship: id) to: (self document root elementNamed: #sheets).
	sheet := XLSXSheet new setWorkbook: self element: (self document root elementsAt: #sheets named: #sheet) last.
	self placesMoved.
	(addedSheets ifNil: [ addedSheets := IdentitySet new ]) add: sheet.
	^ sheets add: sheet
]

{ #category : 'enumerating' }
XLSXWorkbook >> allFormulaTokensDo: aBlock [
	"Evaluate the block with each word of each formula of the cells, the names and the tables."

	self sheets do: [ :sheet |
			sheet formulaCellsDo: [ :cell | (cell formulaObject tokensAt: cell reference) do: aBlock ].
			sheet tables do: [ :table | table formulaElements do: [ :each | (XLSXFormulaScanner tokensOf: each text) do: aBlock ] ] ].
	self names do: [ :each | (XLSXFormulaScanner tokensOf: each formula) do: aBlock ]
]

{ #category : 'accessing' }
XLSXWorkbook >> allSheets [
	"The sheets in the order of their tabs, with those that hold a chart or a dialog and no cells."

	^ sheets
]

{ #category : 'private' }
XLSXWorkbook >> askForCalculation [
	"Excel computes a workbook when it opens it only if the workbook asks for it."

	| document element |
	document := self document.
	element := document root elementNamed: #calcPr.
	element
		ifNotNil: [ (element booleanAt: #fullCalcOnLoad) ifFalse: [ document setAttribute: #fullCalcOnLoad of: element to: 1 ] ]
		ifNil: [
				document
					add: ('<{1} fullCalcOnLoad="1"/>' format: { (document prefixed: 'calcPr') })
					to: document root
					before: self elementNamesAfterCalculation ]
]

{ #category : 'private' }
XLSXWorkbook >> asksForCalculation: anElement [
	"The program that wrote these settings did not compute all, and leaves it to Excel."

	^ (anElement booleanAt: #fullCalcOnLoad) or: [ (anElement booleanAt: #calcCompleted default: true) not ]
]

{ #category : 'writing' }
XLSXWorkbook >> bytes [
	"The whole file."

	^ ByteArray streamContents: [ :stream | self writeOn: stream ]
]

{ #category : 'accessing' }
XLSXWorkbook >> calendar [

	^ calendar ifNil: [
			  calendar := XLSXCalendar new.
			  (self document root elementNamed: #workbookPr) ifNotNil: [ :element | calendar startsIn1904: (element booleanAt: #date1904) ].
			  calendar ]
]

{ #category : 'accessing' }
XLSXWorkbook >> cellsWithoutResult [
	"The formulas that have no value now, because of an edit or because the program that wrote the file did not compute them. I look at all the cells the first time only. What reads one of the cells that I find then has no right value either. A wrong file may have another formula in the area of an array formula, which is then computed each time with it."

	| found |
	self updateResults.
	found := cellsWithoutResult
		         ifNil: [ cellsWithoutResult := self findCellsWithoutResult ]
		         ifNotNil: [ self forgetCellsWithResult reject: [ :each | each resultArea isOneCell ] ].
	found ifNotEmpty: [
			found do: [ :each | self changed: each resultArea in: each sheet ].
			self
				updateResults;
				forgetCellsWithResult ].
	^ cellsWithoutResult asArray
]

{ #category : 'editing' }
XLSXWorkbook >> changed: anArea in: aSheet [

	changedAreas ifNil: [ changedAreas := OrderedCollection new ].
	changedAreas add: aSheet -> anArea
]

{ #category : 'checking' }
XLSXWorkbook >> checkExtensionOf: aFileReference [
	"Excel does not open a file whose name says something else about macros than its content."

	| extension type |
	extension := aFileReference extension asLowercase.
	type := part contentType ifNil: [ ^ self ].
	(#( 'xlsx' 'xltx' ) includes: extension) & (type includesSubstring: 'macroEnabled') ifTrue: [
		XLSXEditError signal: 'The workbook is one with macros. Give the file the extension .xlsm, or Excel does not open it.' ].
	(#( 'xlsm' 'xltm' ) includes: extension) & (type includesSubstring: 'macroEnabled') not ifTrue: [
		XLSXEditError signal: 'The workbook is one without macros. Give the file the extension .xlsx, or Excel does not open it.' ]
]

{ #category : 'private' }
XLSXWorkbook >> checkHasSheet: aSheet [

	(sheets includes: aSheet) ifFalse: [
		XLSXValueError signal: ('The sheet {1} is not in the workbook.' format: { aSheet name printString }) ]
]

{ #category : 'private' }
XLSXWorkbook >> checkSheetName: aString [

	self checkSheetName: aString for: nil
]

{ #category : 'private' }
XLSXWorkbook >> checkSheetName: aString for: aSheet [
	"The sheet has the name already, or it is nil."

	(self reasonAgainstName: aString for: aSheet) ifNotNil: [ :reason |
			XLSXValueError signal: ('A sheet cannot have the name {1}: {2}.' format: {
						 aString printString.
						 reason }) ]
]

{ #category : 'checking' }
XLSXWorkbook >> checkType [

	| type root |
	type := (part contentType ifNil: [ '' ]) asLowercase.
	((type includesSubstring: 'sheet.binary') or: [ part name endsWith: '.bin' ]) ifTrue: [
		XLSXUnsupportedFormatError signal: 'The file is a binary workbook, .xlsb. This library reads .xlsx and .xlsm.' ].
	root := self document root.
	root name = #workbook ifFalse: [
			XLSXUnsupportedFormatError signal:
				('The file is another document of Office than a workbook: its main part is {1}.' format: { part name }) ].
	(#( 'http://schemas.openxmlformats.org/spreadsheetml/2006/main' 'http://purl.oclc.org/ooxml/spreadsheetml/main' ) includes:
		 root namespace) ifFalse: [
			XLSXUnsupportedFormatError signal:
				('The workbook is in a variant of the format that this library does not read: {1}.' format: { root namespace printString }) ]
]

{ #category : 'private' }
XLSXWorkbook >> dependencies [

	^ dependencies ifNil: [ dependencies := XLSXDependencies on: self ]
]

{ #category : 'accessing' }
XLSXWorkbook >> document [
	"The XML of the workbook, which names the sheets."

	^ part document
]

{ #category : 'private' }
XLSXWorkbook >> dropResultsOf: dependents [

	| stale |
	stale := OrderedDictionary new.
	dependents do: [ :each | (stale at: each sheet ifAbsentPut: [ OrderedCollection new ]) add: each resultArea ].
	stale keysAndValuesDo: [ :sheet :found | sheet dropResultsInEach: found ]
]

{ #category : 'editing' }
XLSXWorkbook >> dropVolatileResults [
	"Remove the results that may be wrong although no cell changed: those of NOW, RAND and the like, and of what depends on them."

	self updateResults.
	self dropResultsOf: self dependencies volatileDependents
]

{ #category : 'private' }
XLSXWorkbook >> elementNamesAfterCalculation [
	"The elements that the format wants after the settings of the calculation."

	^ #( oleSize customWorkbookViews pivotCaches smartTagPr smartTagTypes webPublishing fileRecoveryPr webPublishObjects
	     extLst AlternateContent )
]

{ #category : 'private' }
XLSXWorkbook >> ensureView [
	"The view of a sheet belongs to a view of the workbook."

	| document |
	document := self document.
	(document root elementNamed: #bookViews) ifNil: [
			document
				add: ('<{1}><{2}/></{1}>' format: {
							 (document prefixed: 'bookViews').
							 (document prefixed: 'workbookView') })
				to: document root
				before: #( sheets ) ]
]

{ #category : 'private' }
XLSXWorkbook >> findCellsWithoutResult [
	"A sheet whose rows are made when the workbook is written has no cells to look at."

	| found |
	found := IdentitySet new.
	self sheets select: [ :each | each rowSource isNil ] thenDo: [ :sheet |
			sheet rows do: [ :row |
					| isMissing |
					isMissing := false.
					row formulaCellsDo: [ :each | each needsResult ifTrue: [ isMissing := true ] ].
					isMissing ifTrue: [ row cells select: [ :each | each needsResult ] thenDo: [ :each | found add: each ] ] ] ].
	^ found
]

{ #category : 'private' }
XLSXWorkbook >> forgetCellsWithResult [
	"Keep the formulas that still have to be computed, and answer them."

	^ cellsWithoutResult := cellsWithoutResult select: [ :each | each needsResult and: [ each isInSheet ] ]
]

{ #category : 'private' }
XLSXWorkbook >> forgetCellsWithoutResult [
	"The cells that I noted are read again from the file, so they will be other objects."

	cellsWithoutResult := nil
]

{ #category : 'results' }
XLSXWorkbook >> forgetDependencies [
	"The places of the formulas are no longer those that I noted."

	dependencies := nil
]

{ #category : 'private' }
XLSXWorkbook >> forgetSheet: aSheet [

	| elements |
	elements := self document root elementsAt: #sheets named: #sheet.
	self document removeElement: (elements at: (sheets indexOf: aSheet)).
	part relationships remove: aSheet relationship.
	sheets remove: aSheet
]

{ #category : 'editing' }
XLSXWorkbook >> formulaAdded: aCell [

	dependencies ifNotNil: [ dependencies addCell: aCell ].
	self resultDropped: aCell.
	self removeCalculationChain
]

{ #category : 'editing' }
XLSXWorkbook >> formulaRemoved [

	self removeCalculationChain
]

{ #category : 'testing' }
XLSXWorkbook >> hasMacros [

	^ (part relationships partOfType: 'vbaProject') isNotNil
]

{ #category : 'testing' }
XLSXWorkbook >> hasOldResults [
	"Whether the file says that its results may be wrong: another program changed it and left the computation to Excel."

	^ hasOldResults
]

{ #category : 'accessing' }
XLSXWorkbook >> hasOldResults: aBoolean [

	hasOldResults := aBoolean
]

{ #category : 'initialization' }
XLSXWorkbook >> initialize [

	super initialize.
	needsCalculation := formulasMoved := orderChanged := hasOldResults := false
]

{ #category : 'testing' }
XLSXWorkbook >> isAddedSheet: aSheet [
	"Whether the sheet was added after the last time that the results were updated."

	^ addedSheets isNotNil and: [ addedSheets includes: aSheet ]
]

{ #category : 'editing' }
XLSXWorkbook >> moveSheet: aSheet to: aPosition [
	"Give the sheet another place among the tabs. The first one has the position 1, and hidden sheets count too. The names, the open tab and the formulas stay with their sheets. An error is signaled, and nothing changes, when a formula uses all the sheets between two others and they would not be the same."

	(self planToMoveSheet: aSheet to: aPosition) run
]

{ #category : 'accessing' }
XLSXWorkbook >> nameAt: aString [
	"The name that all sheets may use, or nil."

	^ self names detect: [ :each | (each name isSameXLSXNameAs: aString) and: [ each sheet isNil ] ] ifNone: [ nil ]
]

{ #category : 'accessing' }
XLSXWorkbook >> names [
	"The names that the workbook gives to areas and formulas."

	^ (self document root elementsAt: #definedNames named: #definedName) collect: [ :each |
		  XLSXName new setWorkbook: self element: each ]
]

{ #category : 'accessing' }
XLSXWorkbook >> needsCalculation [
	"Whether a formula lost its result in an edit, or is new and has none."

	self updateResults.
	^ needsCalculation
]

{ #category : 'accessing' }
XLSXWorkbook >> needsCalculation: aBoolean [
	"Whether Excel has to compute all formulas when it opens the file."

	needsCalculation := aBoolean
]

{ #category : 'private' }
XLSXWorkbook >> noteCellWithoutResult: aCell [

	cellsWithoutResult ifNotNil: [ cellsWithoutResult add: aCell ]
]

{ #category : 'accessing' }
XLSXWorkbook >> package [
	^ package
]

{ #category : 'accessing' }
XLSXWorkbook >> part [
	^ part
]

{ #category : 'results' }
XLSXWorkbook >> placesMoved [
	"The functions that say where a cell is, such as ROW, may have another result."

	formulasMoved := true
]

{ #category : 'editing' }
XLSXWorkbook >> planToMoveSheet: aSheet to: aPosition [
	"See #planToRemoveSheet:."

	self checkHasSheet: aSheet.
	(aPosition isInteger and: [ aPosition between: 1 and: sheets size ]) ifFalse: [
			XLSXValueError signal: ('The workbook has {1} sheets, and none can have the position {2}.' format: {
						 sheets size.
						 aPosition }) ].
	^ XLSXSheetReorderingPlan for: (XLSXSheetReordering of: aSheet to: aPosition)
]

{ #category : 'editing' }
XLSXWorkbook >> planToRemoveSheet: aSheet [
	"The same edit, which says why it is not possible or which parts it changes, and is made only when it runs."

	self checkHasSheet: aSheet.
	^ XLSXSheetRemovalPlan for: (XLSXSheetRemoval of: aSheet)
]

{ #category : 'editing' }
XLSXWorkbook >> planToRenameSheet: aSheet to: aString [
	"See #planToRemoveSheet:."

	self checkHasSheet: aSheet.
	self checkSheetName: aString for: aSheet.
	^ XLSXSheetRenamingPlan for: (XLSXSheetRenaming of: aSheet to: aString)
]

{ #category : 'printing' }
XLSXWorkbook >> printOn: aStream [

	super printOn: aStream.
	sheets ifNil: [ ^ self ].
	aStream nextPut: $(.
	sheets do: [ :each | aStream print: each name ] separatedBy: [ aStream space ].
	aStream nextPut: $)
]

{ #category : 'initialization' }
XLSXWorkbook >> readCalculation [

	(self document root elementNamed: #calcPr) ifNotNil: [ :element | hasOldResults := self asksForCalculation: element ]
]

{ #category : 'initialization' }
XLSXWorkbook >> readSheets [

	sheets := (self document root elementsAt: #sheets named: #sheet) asOrderedCollection collect: [ :each |
		          XLSXSheet new setWorkbook: self element: each ]
]

{ #category : 'private' }
XLSXWorkbook >> reasonAgainstName: aString for: aSheet [
	"The rules of Excel, which repairs a workbook that breaks them. It counts a character beyond the first 65536 of Unicode as two."

	aString trimBoth ifEmpty: [ ^ 'it is empty' ].
	aString size + (aString count: [ :each | each charCode > 65535 ]) > 31 ifTrue: [ ^ 'it has more than 31 characters' ].
	(aString anySatisfy: [ :each | (':\/?*[]' includes: each) or: [ each charCode < 32 ] ]) ifTrue: [
		^ 'it has one of the characters : \ / ? * [ ]' ].
	(aString first = $' or: [ aString last = $' ]) ifTrue: [ ^ 'it begins or ends with an apostrophe' ].
	(aString isSameXLSXNameAs: 'History') ifTrue: [ ^ 'Excel keeps it for itself' ].
	(sheets anySatisfy: [ :each | each ~~ aSheet and: [ each isNamed: aString ] ]) ifTrue: [ ^ 'another sheet has it' ].
	^ nil
]

{ #category : 'private' }
XLSXWorkbook >> relationshipNamespace [
	"The one of the attributes that name a relationship. The strict variant of the format has its own."

	^ (self document root namespace includesSubstring: 'purl.oclc.org')
		  ifTrue: [ 'http://purl.oclc.org/ooxml/officeDocument/relationships' ]
		  ifFalse: [ 'http://schemas.openxmlformats.org/officeDocument/2006/relationships' ]
]

{ #category : 'private' }
XLSXWorkbook >> removeCalculationChain [
	"The order in which Excel computed the formulas last time. Excel makes a new one, but repairs a file whose old one names a cell without a formula."

	(part relationships ofType: 'calcChain') do: [ :each |
			each part ifNotNil: [ :chain | package removePart: chain ].
			part relationships remove: each ]
]

{ #category : 'editing' }
XLSXWorkbook >> removeSheet: aSheet [
	"Remove the sheet with its comments, its drawings and its own names. An error is signaled, and nothing changes, when a formula, a name or a chart of another sheet needs it."

	(self planToRemoveSheet: aSheet) run
]

{ #category : 'editing' }
XLSXWorkbook >> renameSheet: aSheet to: aString [
	"Give the sheet another name. The formulas, the names, the charts, the links and the pivot tables that use the old one get the new one too. The strings in formulas and the macros keep what they say."

	(self planToRenameSheet: aSheet to: aString) run
]

{ #category : 'editing' }
XLSXWorkbook >> resultDropped: aCell [

	self needsCalculation: true.
	self noteCellWithoutResult: aCell
]

{ #category : 'editing' }
XLSXWorkbook >> resultsAdded: cells [
	"These formulas have a result again, which the next edit may make wrong."

	dependencies ifNil: [ ^ self ].
	cells do: [ :each | dependencies renewCell: each ].
	dependencies isWorn ifTrue: [ self forgetDependencies ]
]

{ #category : 'editing' }
XLSXWorkbook >> resultsComplete [
	"Each formula has its result, so Excel need not compute the workbook when it opens it, even when the file asked for it before."

	| element |
	self needsCalculation: false.
	element := self document root elementNamed: #calcPr.
	(element isNotNil and: [ self asksForCalculation: element ]) ifFalse: [ ^ self ].
	self document edit: [ #( fullCalcOnLoad calcCompleted ) do: [ :each | self document removeAttribute: each of: element ] ]
]

{ #category : 'editing' }
XLSXWorkbook >> rowToggled: aRow [
	"The row is hidden now, or shown again. SUBTOTAL and AGGREGATE may have another result."

	toggledRows ifNil: [ toggledRows := OrderedCollection new ].
	toggledRows add: aRow sheet -> (XLSXArea
			 firstRow: aRow number
			 column: 1
			 lastRow: aRow number
			 column: XLSXReference maximumColumn)
]

{ #category : 'private' }
XLSXWorkbook >> setName: aName of: aSheet to: aFormula [
	"Give the sheet a hidden name of its own, or remove the name when the formula is nil."

	| list index old source |
	list := self document root elementNamed: #definedNames.
	index := (sheets indexOf: aSheet) - 1.
	old := list ifNotNil: [
			       list elements
				       detect: [ :each | (each attributeAt: #name) = aName and: [ (each integerAt: #localSheetId) = index ] ]
				       ifNone: [ nil ] ].
	old ifNotNil: [
			aFormula ifNotNil: [ ^ self document setText: aFormula of: old ].
			^ self document removeElement: (list elements size = 1
					   ifTrue: [ list ]
					   ifFalse: [ old ]) ].
	aFormula ifNil: [ ^ self ].
	source := '<{1} name="{2}" localSheetId="{3}" hidden="1">{4}</{1}>' format: {
			          (self document prefixed: 'definedName').
			          aName.
			          index.
			          (XLSXXMLWriter escaped: aFormula) }.
	list ifNotNil: [ ^ self document add: source to: list ].
	self document
		add: ('<{1}>{2}</{1}>' format: {
					 (self document prefixed: 'definedNames').
					 source })
		to: self document root
		before: #( calcPr ) , self elementNamesAfterCalculation
]

{ #category : 'initialization' }
XLSXWorkbook >> setPackage: aPackage [

	package := aPackage.
	part := aPackage relationships partOfType: 'officeDocument'.
	part ifNil: [ XLSXFormatError signal: 'The file does not say which of its parts is the workbook.' ].
	self checkType.
	self readSheets.
	self readCalculation
]

{ #category : 'accessing' }
XLSXWorkbook >> sharedStrings [

	^ sharedStrings ifNil: [ sharedStrings := XLSXSharedStrings on: (part relationships partOfType: 'sharedStrings') ]
]

{ #category : 'private' }
XLSXWorkbook >> sheetElementNamed: aString relationship: anIdentifier [
	"The number of a sheet is never used twice. The prefix of the relationships is declared again, since the file may use another one."

	| number |
	number := sheets inject: 0 into: [ :max :each | max max: (each identifier ifNil: [ 0 ]) ].
	^ '<{1} name="{2}" sheetId="{3}" r:id="{4}" xmlns:r="{5}"/>' format: {
			  (self document prefixed: 'sheet').
			  (XLSXXMLWriter escapedAttribute: aString).
			  (number + 1).
			  anIdentifier.
			  self relationshipNamespace }
]

{ #category : 'accessing' }
XLSXWorkbook >> sheetNamed: aString [

	^ self
		  sheetNamed: aString
		  ifAbsent: [ XLSXValueError signal: ('The workbook has no sheet named {1}.' format: { aString printString }) ]
]

{ #category : 'accessing' }
XLSXWorkbook >> sheetNamed: aString ifAbsent: aBlock [
	"Upper and lower case are the same in the names of sheets."

	^ sheets detect: [ :each | each isNamed: aString ] ifNone: aBlock
]

{ #category : 'accessing' }
XLSXWorkbook >> sheets [
	"The sheets with cells, in the order of their tabs, hidden ones included."

	^ sheets select: [ :each | each isWorksheet ]
]

{ #category : 'editing' }
XLSXWorkbook >> sheetsMoved [
	"The formulas that use all the sheets between two others may read them in another order."

	self placesMoved.
	orderChanged := true
]

{ #category : 'accessing' }
XLSXWorkbook >> styles [

	^ styles ifNil: [ styles := XLSXStyles of: part ]
]

{ #category : 'private' }
XLSXWorkbook >> takeOrder: aCollection [

	sheets := aCollection asOrderedCollection
]

{ #category : 'editing' }
XLSXWorkbook >> updateResults [
	"Remove the results of the formulas that depend on the cells that changed since the last time. An old result is worse than none. The package XLSX-Computation can compute new ones."

	| areas rows |
	(changedAreas isNil and: [ toggledRows isNil and: [ formulasMoved not ] ]) ifTrue: [ ^ self ].
	areas := changedAreas ifNil: [ #(  ) ].
	rows := toggledRows ifNil: [ #(  ) ].
	changedAreas := toggledRows := nil.
	orderChanged ifTrue: [ self dependencies noteNewOrder ].
	self dropResultsOf: (self dependencies dependentsOf: areas placesMoved: formulasMoved toggledRows: rows).
	formulasMoved := orderChanged := false.
	addedSheets := nil
]

{ #category : 'editing' }
XLSXWorkbook >> valueChangedAt: aCell [
	"The formulas that depend on the cell are looked for when somebody asks for their result, or when the workbook is written."

	self changed: aCell reference asXLSXArea in: aCell sheet
]

{ #category : 'writing' }
XLSXWorkbook >> writeOn: aBinaryStream [
	"Write the workbook. What the edits did not touch has the same bytes as in the file."

	sheets ifEmpty: [ XLSXEditError signal: 'A workbook needs a sheet: see #addSheetNamed:.' ].
	self needsCalculation ifTrue: [ self askForCalculation ].
	package writeOn: aBinaryStream
]

{ #category : 'writing' }
XLSXWorkbook >> writeTo: aFileReference [
	"Write the workbook to a file, which may be the one that it comes from. The file is replaced only when all is written."

	| file temporary |
	file := aFileReference asFileReference.
	self checkExtensionOf: file.
	temporary := file parent / ('~{1}.{2}.tmp' format: {
			              file basename.
			              UUID new asString36 }).
	[
		temporary binaryWriteStreamDo: [ :stream | self writeOn: stream ].
		file ensureDelete.
		temporary renameTo: file basename ] ifCurtailed: [ temporary ensureDelete ]
]
