"
I look through one XML document for what says where cells are, and plan the edits for it. The document is what a sheet says besides its rows, or another part, such as a table or the comments of a sheet.

	(XLSXMarkupShift plan: plan document: sheet frame sheet: sheet) planSheet
"
Class {
	#name : 'XLSXMarkupShift',
	#superclass : 'Object',
	#instVars : [
		'plan',
		'shift',
		'document',
		'sheet',
		'formulaArea'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'accessing' }
XLSXMarkupShift class >> ignoredNames [
	"The rows, and where the user looks at the sheet, which does not change."

	^ #( #sheetData #pane #selection )
]

{ #category : 'accessing' }
XLSXMarkupShift class >> listNames [
	"The elements that must not stay when nothing is left in them."

	^ #( #cols #mergeCells #hyperlinks #protectedRanges #ignoredErrors #cellWatches #rowBreaks #colBreaks #dataValidations
	     #conditionalFormattings #sparklines #sparklineGroups #sortState #smartTags #dataRefs #dataConsolidate #ext #extLst )
]

{ #category : 'accessing' }
XLSXMarkupShift class >> neededNames [
	"The elements that the rest of the document needs, so they cannot go with their cells."

	^ #( #scenarios #autoFilter #table #inputCells #singleXmlCell )
]

{ #category : 'accessing' }
XLSXMarkupShift class >> placeAttributes [
	"The elements that say where a cell or an area is, each with the attribute that holds it."

	^ #( #( mergeCell ref ) #( hyperlink ref ) #( sortState ref ) #( sortCondition ref ) #( protectedRange sqref )
	     #( ignoredError sqref ) #( cellWatch r ) #( cellSmartTags r ) #( comment ref ) #( threadedComment ref )
	     #( scenarios sqref ) #( autoFilter ref ) #( table ref ) #( inputCells r ) #( singleXmlCell r ) #( dimension ref ) )
]

{ #category : 'instance creation' }
XLSXMarkupShift class >> plan: aPlan document: aDocument sheet: aSheet [
	"The sheet is the one that the document speaks of."

	^ self new setPlan: aPlan document: aDocument sheet: aSheet
]

{ #category : 'private' }
XLSXMarkupShift >> breakAfter: aNumber [

	aNumber = 0 ifTrue: [ ^ 0 ].
	^ (shift placesFrom: 1 to: aNumber) ifNil: [ 0 ] ifNotNil: [ :places | places second ]
]

{ #category : 'planning' }
XLSXMarkupShift >> checkHeadersOfFilter: anElement [
	"When rows go, the ones with the buttons have to stay."

	| area |
	area := XLSXArea from: (anElement attributeAt: #ref ifAbsent: [ '' ]) ifInvalid: [ ^ self ].
	(shift placeOf: area firstRow) ifNil: [
			plan refuse: ('the row {1} holds the headers of the filter at {2}' format: {
						 area firstRow.
						 area }) ]
]

{ #category : 'private' }
XLSXMarkupShift >> checkUnknown: anElement [
	"An element that I do not know may say where it is with the usual words."

	#( sqref ref sourceRef ) do: [ :attribute |
			(anElement attributeAt: attribute) ifNotNil: [ :old |
					old substrings = (shift areasIn: old) substrings ifFalse: [
							plan refuse: ('{1} has an element {2} for the cells {3}, and this library does not know what it means' format: {
										 self place.
										 anElement qualifiedName.
										 old }) ] ] ]
]

{ #category : 'private' }
XLSXMarkupShift >> dataRowsOf: anArea [
	"The area of the table without its headers and its totals. The formula of a column is for these rows only."

	| root first last |
	root := document root.
	first := anArea firstRow + (root integerAt: #headerRowCount ifAbsent: [ 1 ]).
	last := anArea lastRow - (root integerAt: #totalsRowCount ifAbsent: [ 0 ]).
	^ first <= last
		  ifTrue: [ anArea withRowsFrom: first to: last ]
		  ifFalse: [ anArea ]
]

{ #category : 'testing' }
XLSXMarkupShift >> isMoved [
	"Whether the cells of my sheet move, and not only cells that its formulas use."

	^ shift movesCellsOf: sheet
]

{ #category : 'private' }
XLSXMarkupShift >> newFormulaArea [
	"The cells of the column afterwards. New rows between the headers and the first row of data are data too."

	| rows |
	rows := self dataRowsOf: (shift area: self tableArea).
	^ (shift area: formulaArea) withRowsFrom: rows firstRow to: rows lastRow
]

{ #category : 'accessing' }
XLSXMarkupShift >> place [
	"For the errors."

	^ 'the sheet ' , sheet name printString
]

{ #category : 'private' }
XLSXMarkupShift >> placeAttributeOf: anElement [
	"The attribute that says where the element is, or nil when I do not know the element."

	^ self class placeAttributes detect: [ :each | each first == anElement name ] ifFound: [ :each | each second ] ifNone: [ nil ]
]

{ #category : 'private' }
XLSXMarkupShift >> placesOf: anElement from: aString [
	"The filter of a table covers all but the totals, so it ends with the data, even when rows come between the two."

	| root totals area |
	root := document root.
	(anElement name == #autoFilter and: [ root name == #table ]) ifFalse: [ ^ shift areasIn: aString ].
	totals := root integerAt: #totalsRowCount ifAbsent: [ 0 ].
	area := XLSXArea from: (root attributeAt: #ref ifAbsent: [ '' ]) ifInvalid: [ ^ shift areasIn: aString ].
	(area withRowsFrom: area firstRow to: area lastRow - totals) printString = aString ifFalse: [ ^ shift areasIn: aString ].
	area := (shift area: area) ifNil: [ ^ '' ].
	^ (area withRowsFrom: area firstRow to: area lastRow - totals) printString
]

{ #category : 'planning' }
XLSXMarkupShift >> planColumnsOfFilter: anElement [
	"The filter counts its columns from 0. The rows that a condition hides would stay hidden without it, so its column cannot go."

	| area places gone |
	area := XLSXArea from: (anElement attributeAt: #ref ifAbsent: [ '' ]) ifInvalid: [ ^ self ].
	places := (shift placesFrom: area firstColumn to: area lastColumn) ifNil: [ ^ self ].
	gone := (anElement elementsNamed: #filterColumn) select: [ :each |
			        | column place |
			        column := area firstColumn + (each integerAt: #colId ifAbsent: [ 0 ]).
			        place := shift placeOf: column.
			        (place isNil and: [ each elements isNotEmpty ]) ifTrue: [
					        plan refuse: ('the filter at {1} has a condition on the column {2}' format: {
								         area.
								         (XLSXReference nameOfColumn: column) }) ].
			        place ifNotNil: [
					        plan
						        set: #colId
						        of: each
						        to: place - places first
						        in: document ].
			        place isNil ].
	self removeElements: gone from: anElement
]

{ #category : 'planning' }
XLSXMarkupShift >> planPart [

	self visit: document root
]

{ #category : 'planning' }
XLSXMarkupShift >> planSheet [

	self visitChildrenOf: document root
]

{ #category : 'planning' }
XLSXMarkupShift >> removeElements: elements from: anElement [

	elements do: [ :each | plan edit: document with: [ document removeElement: each ] ].
	(anElement attributeAt: #count) ifNotNil: [
			plan
				set: #count
				of: anElement
				to: anElement elements size - elements size
				in: document ]
]

{ #category : 'private' }
XLSXMarkupShift >> ruleFormula: aString for: areas [

	^ ((XLSXRelativeFormula text: aString sheet: sheet areas: areas) shiftedBy: shift) ifNil: [
		  shift refuseFormula: aString of: ('a conditional format or a data validation of {1}' format: { self place }) in: plan ]
]

{ #category : 'initialization' }
XLSXMarkupShift >> setPlan: aPlan document: aDocument sheet: aSheet [

	plan := aPlan.
	shift := plan shift.
	document := aDocument.
	sheet := aSheet
]

{ #category : 'private' }
XLSXMarkupShift >> tableArea [
	"The area of the table, whose part I read, or nil when it cannot be read."

	^ XLSXArea from: (document root attributeAt: #ref ifAbsent: [ '' ]) ifInvalid: [ nil ]
]

{ #category : 'visiting' }
XLSXMarkupShift >> visit: anElement [
	"Plan the edits for the element and what is in it. Answer whether it has to go, because its cells are lost."

	| name axis |
	name := anElement name.
	(self class ignoredNames includes: name) ifTrue: [ ^ false ].
	(#( conditionalFormatting dataValidation ) includes: name) ifTrue: [ ^ self visitRule: anElement ].
	name == #sparkline ifTrue: [ ^ self visitSparkline: anElement ].
	name == #tableColumns ifTrue: [ ^ self visitTableColumns: anElement ].
	name == #calculatedColumnFormula ifTrue: [ ^ self visitColumnFormula: anElement ].
	name == #totalsRowFormula ifTrue: [ ^ self visitTotalsFormula: anElement ].
	(#( control controlPr ) includes: name) ifTrue: [ self visitControl: anElement ].
	name == #hyperlink ifTrue: [ self visitLink: anElement ].
	name == #dataRef ifTrue: [ ^ self visitConsolidated: anElement ].
	(name == #f and: [ anElement elements isEmpty ]) ifTrue: [
			plan planFormula: anElement of: self place in: document.
			^ false ].
	self isMoved ifFalse: [ ^ self visitChildrenOf: anElement ].
	axis := shift axis.
	(#( sheetView customSheetView ) includes: name) ifTrue: [ (XLSXPaneShift plan: plan document: document view: anElement) run ].
	name == #col ifTrue: [ ^ axis loses: anElement in: self ].
	name == axis breaksName ifTrue: [ ^ self visitBreaks: anElement ].
	name == axis across breaksName ifTrue: [ ^ false ].
	name == #anchor ifTrue: [
			(XLSXDrawingShift plan: plan document: document) planAnchor: anElement.
			^ false ].
	^ (self visitPlaceOf: anElement) or: [ self visitChildrenOf: anElement ]
]

{ #category : 'visiting' }
XLSXMarkupShift >> visitBreaks: anElement [
	"A break is after the row or the column with its number. Two breaks at one place become one."

	| gone kept |
	kept := Set new.
	gone := anElement elements select: [ :each |
			        | new |
			        new := self breakAfter: (each integerAt: #id ifAbsent: [ 0 ]).
			        (new = 0 or: [ kept includes: new ]) or: [
					        kept add: new.
					        plan
						        set: #id
						        of: each
						        to: new
						        in: document.
					        false ] ].
	gone size = anElement elements size ifTrue: [ ^ gone isNotEmpty ].
	self removeElements: gone from: anElement.
	(gone isEmpty or: [ (anElement attributeAt: #manualBreakCount) isNil ]) ifFalse: [
			plan
				set: #manualBreakCount
				of: anElement
				to: ((anElement elements copyWithoutAll: gone) count: [ :each | each booleanAt: #man ])
				in: document ].
	^ false
]

{ #category : 'visiting' }
XLSXMarkupShift >> visitChildrenOf: anElement [
	"Answer whether the element has to go, because all that it lists goes."

	| gone |
	gone := anElement elements select: [ :each | self visit: each ].
	gone ifEmpty: [ ^ false ].
	(gone size = anElement elements size and: [ self class listNames includes: anElement name ]) ifTrue: [ ^ true ].
	(anElement name == #sparklineGroup and: [ gone anySatisfy: [ :each | each name == #sparklines ] ]) ifTrue: [ ^ true ].
	self removeElements: gone from: anElement.
	^ false
]

{ #category : 'visiting' }
XLSXMarkupShift >> visitColumnFormula: anElement [
	"The formula that Excel writes in the new rows of a table. It is written for the first row of data."

	| formula |
	anElement text ifEmpty: [ ^ false ].
	formula := XLSXRelativeFormula text: anElement text sheet: sheet areas: { formulaArea }.
	plan
		setText: ((self isMoved
				  ifTrue: [ formula shiftedBy: shift to: self newFormulaArea ]
				  ifFalse: [ formula shiftedBy: shift ]) ifNil: [ shift refuseFormula: anElement text of: 'a table' in: plan ])
		of: anElement
		in: document.
	^ false
]

{ #category : 'visiting' }
XLSXMarkupShift >> visitConsolidated: anElement [
	"An area that Excel sums up here from other sheets. It may be on any sheet, or in another workbook. Answer whether the element goes."

	| name area new |
	(anElement prefixedAttributeAt: #id) ifNotNil: [ ^ false ].
	name := anElement attributeAt: #sheet ifAbsent: [ ^ false ].
	(shift sheet isNamed: name) ifFalse: [ ^ false ].
	plan
		set: #sheet
		of: anElement
		to: (shift nameOfSheet: name)
		in: document.
	area := XLSXArea from: (anElement attributeAt: #ref ifAbsent: [ '' ]) ifInvalid: [ ^ false ].
	new := (shift area: area) ifNil: [
			       plan refuse: ('{1} sums up the cells {2}' format: {
						        self place.
						        area }) ].
	plan
		set: #ref
		of: anElement
		to: new
		in: document.
	^ false
]

{ #category : 'visiting' }
XLSXMarkupShift >> visitControl: anElement [

	#( linkedCell listFillRange ) do: [ :each |
			plan
				planFormulaAt: each
				of: anElement
				place: 'a control'
				sheet: sheet
				in: document ]
]

{ #category : 'visiting' }
XLSXMarkupShift >> visitLink: anElement [
	"The place that the link leads to. With a relationship, it is a place in another file."

	(anElement prefixedAttributeAt: #id) ifNotNil: [ ^ self ].
	(anElement attributeAt: #location) ifNotNil: [ :location |
			plan
				set: #location
				of: anElement
				to: (shift linkTo: location)
				in: document ]
]

{ #category : 'visiting' }
XLSXMarkupShift >> visitPlaceOf: anElement [
	"The element has an attribute with places, or none."

	| attribute old new |
	attribute := (self placeAttributeOf: anElement) ifNil: [
			             self checkUnknown: anElement.
			             ^ false ].
	old := (anElement attributeAt: attribute) ifNil: [ ^ false ].
	anElement name == #autoFilter ifTrue: [ shift axis planFilter: anElement with: self ].
	new := self placesOf: anElement from: old.
	new ifEmpty: [
			anElement name == #dimension ifFalse: [
					(self class neededNames includes: anElement name) ifFalse: [ ^ true ].
					plan refuse: ('the element {1} of {2} needs the cells {3}' format: {
								 anElement name.
								 self place.
								 old }) ].
			new := 'A1' ].
	(anElement name == #mergeCell and: [ (new includes: $:) not ]) ifTrue: [ ^ true ].
	plan
		set: attribute
		of: anElement
		to: new
		in: document.
	^ false
]

{ #category : 'visiting' }
XLSXMarkupShift >> visitRule: anElement [
	"A conditional format or a data validation. The usual one has its areas in an attribute, and the one of an extension in an element."

	| list old areas new |
	list := anElement elementNamed: #sqref.
	old := list ifNil: [ anElement attributeAt: #sqref ifAbsent: [ '' ] ] ifNotNil: [ list text ].
	areas := XLSXArea listFrom: old.
	new := self isMoved
		       ifTrue: [ shift ruleAreasIn: old ]
		       ifFalse: [ old ].
	(new isEmpty and: [ areas isNotEmpty ]) ifTrue: [ ^ true ].
	anElement withAllElementsDo: [ :each |
			((#( formula formula1 formula2 f ) includes: each name) and: [ each elements isEmpty and: [ each text isNotEmpty ] ]) ifTrue: [
				plan setText: (self ruleFormula: each text for: areas) of: each in: document ].
			each name == #cfvo ifTrue: [
					(each attributeAt: #val) ifNotNil: [ :value |
							plan
								set: #val
								of: each
								to: (self ruleFormula: value for: areas)
								in: document ] ] ].
	new = old ifTrue: [ ^ false ].
	list
		ifNil: [
				plan
					set: #sqref
					of: anElement
					to: new
					in: document ]
		ifNotNil: [ plan setText: new of: list in: document ].
	^ false
]

{ #category : 'visiting' }
XLSXMarkupShift >> visitSparkline: anElement [
	"A small chart in one cell."

	| list new |
	list := anElement elementNamed: #sqref.
	(list isNotNil and: [ self isMoved ]) ifTrue: [
			new := shift areasIn: list text.
			new ifEmpty: [ ^ true ].
			plan setText: new of: list in: document ].
	(anElement elementsNamed: #f) do: [ :each | plan planFormula: each of: 'a sparkline' in: document ].
	^ false
]

{ #category : 'visiting' }
XLSXMarkupShift >> visitTableColumns: anElement [
	"The columns of a table have no address, but the order of the cells. A column goes with its cells."

	| area gone |
	area := self dataRowsOf: (self tableArea ifNil: [ ^ false ]).
	gone := OrderedCollection new.
	anElement elements withIndexDo: [ :each :index |
			formulaArea := area withColumnsFrom: area firstColumn + index - 1 to: area firstColumn + index - 1.
			(self isMoved and: [ (shift area: formulaArea) isNil ])
				ifTrue: [ gone add: each ]
				ifFalse: [ self visitChildrenOf: each ] ].
	gone ifNotEmpty: [ self removeElements: gone from: anElement ].
	^ false
]

{ #category : 'visiting' }
XLSXMarkupShift >> visitTotalsFormula: anElement [
	"The formula of the cell below the column, which says the same."

	anElement text ifEmpty: [ ^ false ].
	plan
		setText: ((shift formula: anElement text ofTotalsIn: sheet) ifNil: [
				 shift refuseFormula: anElement text of: 'the totals of a table' in: plan ])
		of: anElement
		in: document.
	^ false
]

{ #category : 'visiting' }
XLSXMarkupShift >> visitWidths: anElement [
	"The element gives some columns together a width, a style and a group."

	| places |
	places := (shift
		           placesFrom: (anElement integerAt: #min ifAbsent: [ ^ false ])
		           to: (anElement integerAt: #max ifAbsent: [ ^ false ])) ifNil: [ ^ true ].
	plan
		set: #min
		of: anElement
		to: places first
		in: document;
		set: #max
		of: anElement
		to: places second
		in: document.
	^ false
]
