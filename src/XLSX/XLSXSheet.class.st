"
I am a sheet of a workbook. I give the values of my cells by their address, or row after row.

	sheet at: 'B2'.	""the value: a number, a string, a boolean, a date, nil...""
	sheet cellAt: 'B2'.	""the cell, which knows its formula and its style too""
	sheet rowsDo: [ :row | row values ]	""this does not keep the rows in memory""
"
Class {
	#name : 'XLSXSheet',
	#superclass : 'Object',
	#instVars : [
		'workbook',
		'part',
		'rows',
		'name',
		'identifier',
		'relationship',
		'state',
		'source',
		'frame',
		'sharedFormulas',
		'relationshipId',
		'isChanged',
		'removedRanges',
		'contentStart',
		'contentStop',
		'mergedIndex',
		'arrayIndex',
		'tables',
		'extent',
		'arrayAreas',
		'columnStyles',
		'rowSource',
		'lastColumn'
	],
	#category : 'XLSX-Model',
	#package : 'XLSX',
	#tag : 'Model'
}

{ #category : 'accessing' }
XLSXSheet class >> elementNames [
	"The elements of a sheet in the order of the format. A program may add AlternateContent before the drawings, and Excel wants the order."

	^ #( sheetPr dimension sheetViews sheetFormatPr cols sheetData sheetCalcPr sheetProtection protectedRanges scenarios autoFilter
	     sortState dataConsolidate customSheetViews mergeCells phoneticPr conditionalFormatting dataValidations hyperlinks printOptions
	     pageMargins pageSetup headerFooter rowBreaks colBreaks customProperties cellWatches ignoredErrors smartTags drawing legacyDrawing
	     legacyDrawingHF drawingHF picture oleObjects AlternateContent controls webPublishItems tableParts extLst )
]

{ #category : 'private' }
XLSXSheet >> addArrayArea: anArea [

	arrayAreas := (arrayAreas ifNil: [ OrderedCollection new ])
		              add: anArea;
		              yourself.
	arrayIndex := nil
]

{ #category : 'collections' }
XLSXSheet >> addDictionaries: aCollection [
	"Add a row for each dictionary. The first row of the sheet gives the keys. When the sheet is empty, I write all the keys in its first row."

	(XLSXRecords of: self) addAll: aCollection
]

{ #category : 'editing' }
XLSXSheet >> addRow: values [
	"Put the values in the row after the last one that has a value, from the column A. A nil leaves its cell as it is. Answer the row."

	| number |
	self checkIsWorksheet.
	number := self lastRowWithValues + 1.
	values withIndexDo: [ :each :column | each ifNotNil: [ self at: (XLSXReference row: number column: column) put: each ] ].
	^ self rowToEditAt: number
]

{ #category : 'collections' }
XLSXSheet >> addRows: aCollection [
	"Add a row for each collection of values. See #addRow:."

	aCollection do: [ :each | self addRow: each ]
]

{ #category : 'layout' }
XLSXSheet >> addTableNamed: aString area: anArea [
	"Make a table of cells that have their values already. The first row holds the names of the columns, which are different strings. Answer the table."

	^ (XLSXTableMaker of: self) make: aString in: (XLSXArea from: anArea)
]

{ #category : 'private' }
XLSXSheet >> addToFrame: aString named: aSymbol [
	"Add an element at the place that the format gives to its name."

	| order |
	order := self class elementNames.
	self frame add: aString to: frame root before: (order allButFirst: (order indexOf: aSymbol))
]

{ #category : 'layout' }
XLSXSheet >> areaMerged: anArea [

	mergedIndex := nil
]

{ #category : 'private' }
XLSXSheet >> arrayAreaAtRow: aRow column: aColumn [
	"The area of the array formula or of the data table that fills the cell with others, or nil. I know them once I keep my rows."

	arrayAreas ifNil: [ ^ nil ].
	arrayIndex ifNil: [
			arrayIndex := XLSXCoverIndex new.
			arrayAreas do: [ :each | arrayIndex add: each value: each ] ].
	^ arrayIndex valueAtRow: aRow column: aColumn
]

{ #category : 'accessing' }
XLSXSheet >> arrayAreas [
	"The areas that one array formula or data table fills. I know them once I keep my rows."

	self rows.
	^ arrayAreas ifNil: [ #(  ) ]
]

{ #category : 'collections' }
XLSXSheet >> asArrays [
	"The values from the cell A1 to the last row and the last column with a value: an array of rows of the same size, with nil for an empty cell."

	^ (XLSXRecords of: self) arrays
]

{ #category : 'collections' }
XLSXSheet >> asDictionaries [
	"A dictionary for each row with values after the first one, which gives the keys as strings."

	^ (XLSXRecords of: self) dictionaries
]

{ #category : 'accessing' }
XLSXSheet >> at: anAddress [
	"The value of the cell, or nil when it is empty."

	^ (self cellAt: anAddress) ifNotNil: [ :cell | cell value ]
]

{ #category : 'accessing' }
XLSXSheet >> at: anAddress put: anObject [
	"Put a value in the cell and keep its style: a number, a string, a boolean, a Date, a DateAndTime, a Time, a Duration, an XLSXErrorValue, an XLSXFormula, or nil for no value. A formula that was there is removed. A string that starts with an equals sign stays a string."

	| reference content |
	reference := XLSXReference from: anAddress.
	content := anObject asXLSXContentIn: workbook calendar.
	self checkIsWorksheet.
	content formula ifNotNil: [ :text |
			self at: reference putFormula: text.
			^ anObject ].
	self checkContent: content at: reference.
	(anObject ifNil: [ self cellAt: reference ] ifNotNil: [ self cellToEditAt: reference ]) ifNotNil: [ :cell |
		cell takeContent: content ].
	^ anObject
]

{ #category : 'accessing' }
XLSXSheet >> at: anAddress putFormula: aString [
	"The formula is as the file writes it: function names in English, and commas between the arguments. The equals sign is not needed. The cell has no value until Excel or another program computes the workbook."

	| reference text |
	reference := XLSXReference from: anAddress.
	text := XLSXFormula checkedText: aString.
	self checkIsWorksheet.
	self checkFormulaAt: reference.
	(self cellToEditAt: reference) takeFormulaText: text.
	^ aString
]

{ #category : 'editing' }
XLSXSheet >> beChanged [
	"From here on my part has the contents that I write, so I read the ones of the file first."

	self isChanged ifTrue: [ ^ self ].
	self frame.
	isChanged := true.
	self part contentsBlock: [ :stream | XLSXSheetWriter write: self on: stream ]
]

{ #category : 'editing' }
XLSXSheet >> cellAdded: aReference [
	"The sheet says which area its cells take."

	self noteColumn: aReference column.
	extent := extent ifNil: [ aReference asXLSXArea ] ifNotNil: [ extent including: aReference ]
]

{ #category : 'accessing' }
XLSXSheet >> cellAt: anAddress [
	"The cell, or nil when the file has none there. The address is a string such as 'B2', or a point such as 2@2."

	| reference |
	reference := XLSXReference from: anAddress.
	^ (self rowAt: reference row) ifNotNil: [ :row | row cellAt: reference column ]
]

{ #category : 'accessing' }
XLSXSheet >> cellToEditAt: anAddress [
	"The cell, which is added when the file has none."

	| reference |
	reference := XLSXReference from: anAddress.
	^ (self rowToEditAt: reference row) cellToEditAt: reference column
]

{ #category : 'enumerating' }
XLSXSheet >> cellsDo: aBlock [

	self rowsDo: [ :row | row cells do: aBlock ]
]

{ #category : 'accessing' }
XLSXSheet >> cellsIn: anArea do: aBlock [
	"Evaluate the block with each cell that the file has in the area."

	self rows
		select: [ :row | row number between: anArea firstRow and: anArea lastRow ]
		thenDo: [ :row | row cells select: [ :each | each column between: anArea firstColumn and: anArea lastColumn ] thenDo: aBlock ]
]

{ #category : 'checking' }
XLSXSheet >> checkArrayAt: aReference [

	self rows.
	(self arrayAreaAtRow: aReference row column: aReference column) ifNotNil: [ :area |
			XLSXEditError signal:
				('{1} is part of {2}, which one array formula or data table fills. Its cells cannot change one by one.' format: {
						 aReference.
						 area }) ]
]

{ #category : 'checking' }
XLSXSheet >> checkContent: aContent at: aReference [
	"Refuse what would leave the sheet broken, so that Excel would repair it or lose the value."

	aContent text ifNil: [ self checkArrayAt: aReference ] ifNotNil: [ self checkIsFreeAt: aReference ].
	self tables do: [ :each | each checkContent: aContent at: aReference ]
]

{ #category : 'checking' }
XLSXSheet >> checkFormulaAt: aReference [

	self checkIsFreeAt: aReference.
	self tables do: [ :each | each checkFormulaAt: aReference ]
]

{ #category : 'checking' }
XLSXSheet >> checkHasRows [

	rowSource ifNil: [ ^ self ].
	XLSXEditError signal:
		('The rows of the sheet {1} are made when the workbook is written. Its cells can be read after the file is opened again.'
			 format: { name printString })
]

{ #category : 'checking' }
XLSXSheet >> checkIsFreeAt: aReference [

	self checkArrayAt: aReference.
	(self mergedIndex valueAtRow: aReference row column: aReference column) ifNotNil: [ :area |
			area first = aReference ifFalse: [
					XLSXEditError signal: ('{1} is inside the merged area {2}, which shows only the value of {3}.' format: {
								 aReference.
								 area.
								 area first }) ] ]
]

{ #category : 'checking' }
XLSXSheet >> checkIsWorksheet [

	self isWorksheet ifFalse: [ XLSXEditError signal: ('The sheet {1} has no cells.' format: { name printString }) ]
]

{ #category : 'editing' }
XLSXSheet >> checkRow: aRow [

	(aRow isInteger and: [ aRow between: 1 and: XLSXReference maximumRow ]) ifFalse: [
		XLSXValueError signal: ('A sheet has no row {1}.' format: { aRow }) ]
]

{ #category : 'editing' }
XLSXSheet >> clearAt: anAddress [
	"Remove the value and the formula, and keep the style."

	self at: anAddress put: nil
]

{ #category : 'accessing' }
XLSXSheet >> contentStart [
	"Where the rows start in the source, or 0 when the file has no element for them."

	^ contentStart ifNil: [ 0 ]
]

{ #category : 'accessing' }
XLSXSheet >> contentStop [

	^ contentStop ifNil: [ 0 ]
]

{ #category : 'editing' }
XLSXSheet >> copyStyleFrom: anAddress to: anArea [
	"Give all the cells of the area the style of one cell."

	| style area |
	style := self styleAt: anAddress.
	area := XLSXArea from: anArea.
	area firstRow to: area lastRow do: [ :row |
	area firstColumn to: area lastColumn do: [ :column | self styleAt: (XLSXReference row: row column: column) put: style ] ]
]

{ #category : 'private' }
XLSXSheet >> dropResultsIn: anArea [

	(self rowsIn: anArea) do: [ :row |
		row cells select: [ :each | each column between: anArea firstColumn and: anArea lastColumn ] thenDo: [ :each | each dropResult ] ]
]

{ #category : 'private' }
XLSXSheet >> dropResultsInCrossing: someAreas [
	"Look at each cell once, because areas that cross each other could make me look at the same cells many times."

	| index |
	index := XLSXCoverIndex new.
	someAreas do: [ :each | index add: each value: each ].
	self rows do: [ :row |
		row cells select: [ :each | (index valueAtRow: row number column: each column) isNotNil ] thenDo: [ :each | each dropResult ] ]
]

{ #category : 'private' }
XLSXSheet >> dropResultsInEach: someAreas [
	"The formula at the start of each area may have another result now. When it is no longer there, the area keeps its values."

	| areas numberOfRows |
	areas := OrderedCollection new.
	numberOfRows := 0.
	someAreas select: [ :each | self isResultArea: each ] thenDo: [ :each |
			each isOneCell
				ifTrue: [ (self cellAt: each first) dropResult ]
				ifFalse: [
						areas add: each.
						numberOfRows := numberOfRows + (each numberOfRows min: self rows size) ] ].
	numberOfRows <= self rows size ifTrue: [ ^ areas do: [ :each | self dropResultsIn: each ] ].
	self dropResultsInCrossing: areas
]

{ #category : 'private' }
XLSXSheet >> extendDimension [

	| element |
	extent ifNil: [ ^ self ].
	element := self frame root elementNamed: #dimension.
	element ifNotNil: [
			| area |
			area := XLSXArea from: (element attributeAt: #ref ifAbsent: [ '' ]) ifInvalid: [ extent ].
			area := (area including: extent first) including: extent last.
			area asString = (element attributeAt: #ref) ifFalse: [ frame setAttribute: #ref of: element to: area ] ].
	extent := nil
]

{ #category : 'layout' }
XLSXSheet >> filterArea [
	"The cells that the filter of the sheet uses, or nil. A table has its own filter."

	^ (XLSXFilter of: self) area
]

{ #category : 'layout' }
XLSXSheet >> filterArea: anArea [
	"Put the buttons of a filter in the first row of the area, such as 'A1:C9'. All rows stay visible. A nil removes the filter."

	(XLSXFilter of: self) area: (anArea ifNotNil: [ XLSXArea from: anArea ])
]

{ #category : 'private' }
XLSXSheet >> forgetRows [
	"Free the memory that I took to look at my rows. I read them again when they are asked for."

	workbook forgetCellsWithoutResult.
	rows := frame := source := contentStart := contentStop := arrayAreas := arrayIndex := mergedIndex := sharedFormulas := nil
]

{ #category : 'accessing' }
XLSXSheet >> formulaAt: anAddress [
	"The formula of the cell without the equals sign, or nil when it has none."

	^ (self cellAt: anAddress) ifNotNil: [ :cell | cell formula ]
]

{ #category : 'enumerating' }
XLSXSheet >> formulaCellsDo: aBlock [

	rows ifNotNil: [ ^ rows do: [ :row | row formulaCellsDo: aBlock ] ].
	self isWorksheet ifTrue: [
		(XLSXSheetReader on: self) rowsDo: [ :row | row cells select: [ :each | each hasFormula ] thenDo: aBlock ] ]
]

{ #category : 'private' }
XLSXSheet >> formulaCellsIn: anArea do: aBlock [
	"The cells are kept, so the block may change them."

	(self rowsIn: anArea)
		select: [ :row | row hasFormulas ]
		thenDo: [ :row | row cells select: [ :each | each hasFormula ] thenDo: aBlock ]
]

{ #category : 'accessing' }
XLSXSheet >> frame [
	"The XML of the sheet without its rows: what I say of columns, merged cells, links and the rest."

	rows ifNil: [ self load ].
	^ frame
]

{ #category : 'writing' }
XLSXSheet >> frameToWrite [
	"My frame with an element that is ready for the rows, and with the area that my cells take now."

	| data |
	self extendDimension.
	data := frame root elementNamed: #sheetData.
	data ifNil: [ self addToFrame: ('<{1}></{1}>' format: { (frame prefixed: 'sheetData') }) named: #sheetData ].
	(data isNotNil and: [ data isEmptyElement and: [ rows isNotEmpty or: [ rowSource isNotNil ] ] ]) ifTrue: [
		frame replaceElement: data with: ('<{1}></{1}>' format: { data qualifiedName }) ].
	^ frame
]

{ #category : 'private' }
XLSXSheet >> frameWithout: start to: stop [
	"The document without the XML of its rows. The places are nil when the sheet has no element for rows."

	^ XLSXDocument
		  on: (start ifNil: [ source ] ifNotNil: [ (source first: start) , (source allButFirst: stop) ])
		  limits: workbook package limits
		  source: part name
]

{ #category : 'layout' }
XLSXSheet >> freezeRows: aNumber columns: anotherNumber [
	"The first rows and columns stay on the screen when the user moves. Two zeros free them."

	(XLSXPanes of: self) freezeRows: aNumber columns: anotherNumber
]

{ #category : 'layout' }
XLSXSheet >> frozenColumns [

	^ (XLSXPanes of: self) columns
]

{ #category : 'layout' }
XLSXSheet >> frozenRows [
	"How many rows stay on the screen when the user moves."

	^ (XLSXPanes of: self) rows
]

{ #category : 'accessing' }
XLSXSheet >> identifier [
	^ identifier
]

{ #category : 'private' }
XLSXSheet >> indexOfRow: anInteger [
	"The place of the row in the list, or the place where it would be, as a negative number."

	| all low high middle number |
	all := self rows.
	low := 1.
	high := all size.
	[ low <= high ] whileTrue: [
			middle := low + high // 2.
			number := (all at: middle) number.
			number = anInteger ifTrue: [ ^ middle ].
			number < anInteger
				ifTrue: [ low := middle + 1 ]
				ifFalse: [ high := middle - 1 ] ].
	^ low negated
]

{ #category : 'initialization' }
XLSXSheet >> initialize [

	super initialize.
	isChanged := false.
	lastColumn := 0
]

{ #category : 'editing columns' }
XLSXSheet >> insertColumns: aNumber before: aColumn [
	"Add empty columns before a column such as 'C' or 3. What is on the right goes further, and all that names a cell follows. The new columns have no style and no width, unless they are in the middle of columns that have one together. An error is signaled, and nothing changes, when something cannot follow."

	(self planToInsertColumns: aNumber before: aColumn) run
]

{ #category : 'editing rows' }
XLSXSheet >> insertRows: aNumber before: aRow [
	"Add empty rows. What is below goes down, and all that names a cell follows: formulas, names, tables, charts, comments. The new rows have no style: see #copyStyleFrom:to:. An error is signaled, and nothing changes, when something cannot follow."

	(self planToInsertRows: aNumber before: aRow) run
]

{ #category : 'testing' }
XLSXSheet >> isChanged [

	^ isChanged
]

{ #category : 'testing' }
XLSXSheet >> isHidden [
	"A hidden sheet may be shown again in Excel, but a very hidden one only by a macro."

	^ state ~= #visible
]

{ #category : 'testing' }
XLSXSheet >> isLoaded [
	"Whether I keep my rows, because somebody asked for one or changed one."

	^ rows isNotNil
]

{ #category : 'testing' }
XLSXSheet >> isNamed: aString [
	"Upper and lower case are the same in the names of sheets."

	^ name isSameXLSXNameAs: aString
]

{ #category : 'private' }
XLSXSheet >> isResultArea: anArea [
	"Whether the formula that fills the area is still there."

	| cell |
	cell := self cellAt: anArea first.
	^ cell isNotNil and: [ cell hasFormula and: [ cell resultArea = anArea ] ]
]

{ #category : 'testing' }
XLSXSheet >> isVeryHidden [

	^ state = #veryHidden
]

{ #category : 'testing' }
XLSXSheet >> isWorksheet [
	"Whether I hold cells, and not only a chart, a dialog or a macro. A sheet whose part the file lost is taken for one with cells."

	relationshipId isEmpty ifTrue: [ ^ false ].
	^ relationship isNil or: [ relationship type = 'worksheet' ]
]

{ #category : 'accessing' }
XLSXSheet >> lastColumn [
	"No cell of mine is after this column. After edits it may be more than needed."

	self rows.
	^ lastColumn
]

{ #category : 'private' }
XLSXSheet >> lastRowWithValues [

	| index |
	index := self rows findLast: [ :each | each cells anySatisfy: [ :cell | cell isEmpty not ] ].
	^ index = 0
		  ifTrue: [ 0 ]
		  ifFalse: [ (rows at: index) number ]
]

{ #category : 'layout' }
XLSXSheet >> linkAt: anAddress [
	"Where the link of the cell goes, or nil. A place of the workbook begins with a number sign: '#Sheet2!A1'."

	^ (XLSXLinks of: self) at: (XLSXReference from: anAddress)
]

{ #category : 'layout' }
XLSXSheet >> linkAt: anAddress put: aString [
	"Link the cell to an address of the web, or to a place of the workbook such as '#Sheet2!A1'. A nil removes the link. The value and the style of the cell do not change."

	(XLSXLinks of: self) at: (XLSXReference from: anAddress) put: aString.
	^ aString
]

{ #category : 'private' }
XLSXSheet >> load [

	| read reader |
	read := OrderedCollection new.
	self isWorksheet ifTrue: [
			source := XLSXXMLScanner utf8From: self part contents.
			reader := XLSXSheetReader new setSheet: self scanner: (part scannerOn: source).
			reader placesDo: [ :row | read add: row ].
			contentStart := reader contentStart.
			contentStop := reader contentStop.
			frame := self frameWithout: contentStart to: contentStop ].
	rows := read
]

{ #category : 'layout' }
XLSXSheet >> mergeArea: anArea [
	"Show the cells of the area, such as 'A1:C1', as one. Only the first one may have a value."

	(XLSXMerger of: self) merge: (XLSXArea from: anArea)
]

{ #category : 'accessing' }
XLSXSheet >> mergedAreaAt: anAddress [
	"The merged area that the cell belongs to, or nil."

	| reference |
	reference := XLSXReference from: anAddress.
	^ self mergedAreas detect: [ :each | each includesRow: reference row column: reference column ] ifNone: [ nil ]
]

{ #category : 'accessing' }
XLSXSheet >> mergedAreas [
	"The areas whose cells are shown as one. Only their first cell has a value."

	self isWorksheet ifFalse: [ ^ #(  ) ].
	^ (self frame root elementsAt: #mergeCells named: #mergeCell) collect: [ :each |
			  XLSXArea from: (each attributeAt: #ref ifAbsent: [ '' ]) ifInvalid: [
					  XLSXFormatError signal: ('The sheet {1} merges the area {2}, which is not possible.' format: {
								   name printString.
								   (each attributeAt: #ref) printString }) ] ]
]

{ #category : 'private' }
XLSXSheet >> mergedIndex [

	mergedIndex ifNil: [
			mergedIndex := XLSXCoverIndex new.
			self mergedAreas do: [ :each | mergedIndex add: each value: each ] ].
	^ mergedIndex
]

{ #category : 'accessing' }
XLSXSheet >> name [
	^ name
]

{ #category : 'initialization' }
XLSXSheet >> name: aString [
	"See XLSXWorkbook>>#renameSheet:to:, which changes the file too."

	name := aString
]

{ #category : 'accessing' }
XLSXSheet >> noteColumn: aColumn [
	"One of my rows has a cell there."

	lastColumn := lastColumn max: aColumn
]

{ #category : 'accessing' }
XLSXSheet >> part [

	^ part ifNil: [
			  part := relationship ifNotNil: [ relationship part ].
			  part ifNil: [
				  XLSXFormatError signal: ('The workbook names the sheet {1}, but the file has no part for it.' format: { name printString }) ].
			  part ]
]

{ #category : 'private' }
XLSXSheet >> passOnFormulaOf: aCell [
	"The first of the other cells that share the formula gets its text, and gives it to the rest."

	| formula followers first area |
	formula := aCell formulaObject.
	followers := OrderedCollection new.
	self formulaCellsIn: formula extent do: [ :each | each formulaObject master == formula ifTrue: [ followers add: each ] ].
	followers ifEmpty: [ ^ sharedFormulas remove: formula ].
	first := followers first.
	area := followers inject: first reference asXLSXArea into: [ :sum :each | sum including: each reference ].
	first takeFormula: (XLSXFormula new
			 setKind: #shared
			 text: first formula
			 area: area
			 sharedIndex: formula sharedIndex;
			 setCell: first reference;
			 setExtent: area).
	sharedFormulas replace: formula with: first formulaObject.
	followers allButFirst do: [ :each | each formulaObject setMaster: first formulaObject ]
]

{ #category : 'private' }
XLSXSheet >> planToInsert: aNumber before: aPlace along: anAxis [

	(aNumber isInteger and: [ aNumber > 0 ]) ifFalse: [
		XLSXValueError signal: ('The number of {1} to add must be 1 or more.' format: { anAxis nouns }) ].
	^ XLSXShiftPlan for: (XLSXInsertion
			   sheet: self
			   axis: anAxis
			   first: aPlace
			   count: aNumber)
]

{ #category : 'editing columns' }
XLSXSheet >> planToInsertColumns: aNumber before: aColumn [
	"The same edit, which says why it is not possible or which parts it changes, and is made only when it runs."

	| column |
	self checkIsWorksheet.
	column := XLSXReference columnFrom: aColumn.
	^ self planToInsert: aNumber before: column along: XLSXAxis columns
]

{ #category : 'editing rows' }
XLSXSheet >> planToInsertRows: aNumber before: aRow [
	"The same edit, which says why it is not possible or which parts it changes, and is made only when it runs."

	self checkIsWorksheet.
	self checkRow: aRow.
	^ self planToInsert: aNumber before: aRow along: XLSXAxis rows
]

{ #category : 'editing columns' }
XLSXSheet >> planToRemoveColumnsFrom: aColumn to: anotherColumn [
	"See #planToInsertColumns:before:."

	self checkIsWorksheet.
	^ self
		  planToRemoveFrom: (XLSXReference columnFrom: aColumn)
		  to: (XLSXReference columnFrom: anotherColumn)
		  along: XLSXAxis columns
]

{ #category : 'private' }
XLSXSheet >> planToRemoveFrom: aPlace to: anotherPlace along: anAxis [

	aPlace <= anotherPlace ifFalse: [
			XLSXValueError signal: ('The {1} {2} is after the {1} {3}.' format: {
						 anAxis noun.
						 (anAxis nameOf: aPlace).
						 (anAxis nameOf: anotherPlace) }) ].
	^ XLSXShiftPlan for: (XLSXRemoval
			   sheet: self
			   axis: anAxis
			   first: aPlace
			   count: anotherPlace - aPlace + 1)
]

{ #category : 'editing rows' }
XLSXSheet >> planToRemoveRowsFrom: aRow to: anotherRow [
	"See #planToInsertRows:before:."

	self checkIsWorksheet.
	self checkRow: aRow.
	self checkRow: anotherRow.
	^ self planToRemoveFrom: aRow to: anotherRow along: XLSXAxis rows
]

{ #category : 'printing' }
XLSXSheet >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: name;
		nextPut: $)
]

{ #category : 'private' }
XLSXSheet >> readCellsOf: aRow [

	^ XLSXSheetReader cellsOf: aRow from: (source copyFrom: aRow start + 1 to: aRow stop)
]

{ #category : 'accessing' }
XLSXSheet >> relationship [
	^ relationship
]

{ #category : 'editing columns' }
XLSXSheet >> removeColumn: aColumn [

	self removeColumnsFrom: aColumn to: aColumn
]

{ #category : 'editing columns' }
XLSXSheet >> removeColumnsFrom: aColumn to: anotherColumn [
	"Remove the columns, such as from 'C' to 'D', with their cells and their comments. What is on the right takes their place, and all that names a cell follows. An error is signaled, and nothing changes, when a formula, a name or a chart needs one of the columns."

	(self planToRemoveColumnsFrom: aColumn to: anotherColumn) run
]

{ #category : 'editing' }
XLSXSheet >> removeRow: aRow [

	self removeRowsFrom: aRow to: aRow
]

{ #category : 'editing rows' }
XLSXSheet >> removeRowsFrom: aRow to: anotherRow [
	"Remove the rows with their cells and their comments. What is below goes up, and all that names a cell follows. An error is signaled, and nothing changes, when a formula, a name or a chart needs one of the rows."

	(self planToRemoveRowsFrom: aRow to: anotherRow) run
]

{ #category : 'accessing' }
XLSXSheet >> removedRanges [

	^ removedRanges ifNil: [ #(  ) ]
]

{ #category : 'accessing' }
XLSXSheet >> rowAt: anInteger [
	"The row with this number, from 1, or nil when the file has none."

	| index |
	index := self indexOfRow: anInteger.
	^ index > 0 ifTrue: [ rows at: index ]
]

{ #category : 'writing' }
XLSXSheet >> rowSource [
	"The block that makes the rows, or nil. See #writeRowsWith:."

	^ rowSource
]

{ #category : 'accessing' }
XLSXSheet >> rowToEditAt: anInteger [
	"The row with this number, which is added when the file has none."

	| index row |
	self checkIsWorksheet.
	index := self indexOfRow: anInteger.
	index > 0 ifTrue: [ ^ rows at: index ].
	(anInteger between: 1 and: XLSXReference maximumRow) ifFalse: [
		XLSXValueError signal: ('A sheet has no row {1}.' format: { anInteger }) ].
	row := XLSXRow new setSheet: self number: anInteger.
	row cells: #(  ).
	rows add: row beforeIndex: index negated.
	self beChanged.
	^ row
]

{ #category : 'accessing' }
XLSXSheet >> rows [
	"The rows that the file has. This keeps the XML of the sheet in memory, but #rowsDo: does not."

	self checkHasRows.
	rows ifNil: [ self load ].
	^ rows
]

{ #category : 'enumerating' }
XLSXSheet >> rowsDo: aBlock [
	"The rows are not kept in memory, so they cannot be edited. See #rows."

	self checkHasRows.
	workbook updateResults.
	rows ifNotNil: [ ^ rows do: aBlock ].
	self isWorksheet ifTrue: [ (XLSXSheetReader on: self) rowsDo: aBlock ]
]

{ #category : 'private' }
XLSXSheet >> rowsIn: anArea [
	"The rows that the area crosses, without looking at the others."

	| first last |
	first := (self indexOfRow: anArea firstRow) abs.
	last := self indexOfRow: anArea lastRow.
	^ self rows copyFrom: first to: (last < 0
			   ifTrue: [ last negated - 1 ]
			   ifFalse: [ last ])
]

{ #category : 'initialization' }
XLSXSheet >> setWorkbook: aWorkbook element: anElement [

	workbook := aWorkbook.
	name := anElement attributeAt: #name ifAbsent: [ '' ].
	identifier := anElement integerAt: #sheetId.
	state := (anElement attributeAt: #state ifAbsent: [ 'visible' ]) asSymbol.
	relationshipId := (anElement prefixedAttributeAt: #id) ifNil: [ '' ].
	relationship := workbook part relationships at: relationshipId
]

{ #category : 'accessing' }
XLSXSheet >> sharedFormulas [
	"The formulas that several cells share."

	^ sharedFormulas ifNil: [ sharedFormulas := XLSXSharedFormulas new ]
]

{ #category : 'moving' }
XLSXSheet >> shiftAreas: aShift [
	"What I remember of the places of my cells."

	extent := extent ifNotNil: [ aShift area: extent ].
	arrayAreas := arrayAreas ifNotNil: [ (arrayAreas collect: [ :each | aShift area: each ]) copyWithout: nil ].
	arrayIndex := mergedIndex := nil
]

{ #category : 'moving' }
XLSXSheet >> shiftColumns: aShift [
	"Take the cells away that are lost, and give the others their new columns. The formulas and the rest are already right."

	self beChanged.
	rows do: [ :each | each shiftColumns: aShift ].
	columnStyles := nil.
	(aShift placeOf: lastColumn) ifNotNil: [ :column | self noteColumn: column ].
	self shiftAreas: aShift
]

{ #category : 'moving' }
XLSXSheet >> shiftRows: aShift [
	"Take the rows away that are lost, and give the others their new numbers. The formulas and the rest are already right."

	| kept |
	self beChanged.
	kept := OrderedCollection new: rows size.
	removedRanges := OrderedCollection withAll: self removedRanges.
	rows do: [ :each |
			(aShift placeOf: each number)
				ifNil: [
						each isNew ifFalse: [
								removedRanges add: {
										each start.
										each stop } ] ]
				ifNotNil: [ :number |
						each number: number.
						kept add: each ] ].
	rows := kept.
	self shiftAreas: aShift
]

{ #category : 'accessing' }
XLSXSheet >> source [
	"The XML of the file, which the places of the rows count in."

	^ source
]

{ #category : 'accessing' }
XLSXSheet >> state [
	"Either #visible, #hidden or #veryHidden."

	^ state
]

{ #category : 'accessing' }
XLSXSheet >> styleAt: anAddress [
	"The style that the cell has, or would have."

	| reference index row |
	reference := XLSXReference from: anAddress.
	row := self rowAt: reference row.
	index := row ifNil: [ 0 ] ifNotNil: [
			         (row cellAt: reference column) ifNotNil: [ :cell | ^ cell style ].
			         row styleIndexForNewCells ].
	index = 0 ifTrue: [ index := self styleIndexOfColumn: reference column ].
	^ workbook styles at: index
]

{ #category : 'accessing' }
XLSXSheet >> styleAt: anAddress put: aStyle [
	"Give the cell a style of this workbook, such as the one of another cell. The value does not change."

	(self cellToEditAt: anAddress) style: aStyle.
	^ aStyle
]

{ #category : 'private' }
XLSXSheet >> styleIndexOfColumn: aColumn [
	"The style that the sheet gives to the empty cells of the column."

	columnStyles ifNil: [
			columnStyles := (self frame root elementsAt: #cols named: #col)
				                collect: [ :each |
						                {
							                (each integerAt: #min ifAbsent: [ 0 ]).
							                (each integerAt: #max ifAbsent: [ 0 ]).
							                (each integerAt: #style ifAbsent: [ 0 ]) } ]
				                as: Array ].
	^ columnStyles detect: [ :each | aColumn between: each first and: each second ] ifFound: [ :each | each third ] ifNone: [ 0 ]
]

{ #category : 'layout' }
XLSXSheet >> tableAdded: aPart [

	tables := nil.
	^ self tables detect: [ :each | each part == aPart ]
]

{ #category : 'accessing' }
XLSXSheet >> tables [
	"The tables of the sheet: areas with a name, whose columns have names."

	relationship ifNil: [ ^ #(  ) ].
	^ tables ifNil: [
			  tables := (self part relationships ofType: 'table')
				            select: [ :each | each part isNotNil ]
				            thenCollect: [ :each | XLSXTable new setSheet: self part: each part ] ]
]

{ #category : 'layout' }
XLSXSheet >> widthOfColumn: aColumn [
	"The width in characters, or nil when the file does not say it. The column is a string such as 'B', or a number from 1."

	^ (XLSXColumns of: self) widthOf: (XLSXReference columnFrom: aColumn)
]

{ #category : 'layout' }
XLSXSheet >> widthOfColumn: aColumn put: aNumber [
	"The width is about the number of digits that the cells show, from 0 to 255."

	(XLSXColumns of: self) widthOf: (XLSXReference columnFrom: aColumn) put: aNumber.
	^ aNumber
]

{ #category : 'accessing' }
XLSXSheet >> workbook [
	^ workbook
]

{ #category : 'writing' }
XLSXSheet >> writeRowsWith: aBlock [
	"Make the rows when the workbook is written, so that a large sheet does not fill the memory. The block gets an XLSXRowStream each time the workbook is written. The sheet must have no rows, and its cells cannot be read before the file is opened again."

	self checkIsWorksheet.
	self rows ifNotEmpty: [ XLSXEditError signal: ('The sheet {1} has rows already.' format: { name printString }) ].
	self beChanged.
	(self frame root elementNamed: #dimension) ifNotNil: [ :element | frame removeElement: element ].
	rowSource := aBlock
]
