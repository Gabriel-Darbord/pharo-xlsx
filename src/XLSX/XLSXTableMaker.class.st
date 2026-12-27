"
I make a table from cells that a sheet has already. The first row gives the names of the columns.

	(XLSXTableMaker of: sheet) make: 'Sales' in: (XLSXArea from: 'A1:C9')
"
Class {
	#name : 'XLSXTableMaker',
	#superclass : 'XLSXSheetPart',
	#instVars : [
		'name',
		'area'
	],
	#category : 'XLSX-Layout',
	#package : 'XLSX',
	#tag : 'Layout'
}

{ #category : 'private' }
XLSXTableMaker >> addPartWith: names [

	| package workbookPart |
	package := sheet workbook package.
	workbookPart := sheet workbook part.
	^ package
		  addPartNamed: (package unusedNameLike: workbookPart folder , 'tables/table{1}.xml')
		  contentType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.table+xml'
		  contents: (self sourceWith: names) utf8Encoded
]

{ #category : 'accessing' }
XLSXTableMaker >> allTables [

	^ sheet workbook sheets flatCollect: [ :each | each tables ]
]

{ #category : 'private' }
XLSXTableMaker >> checkArea [

	area numberOfRows < 2 ifTrue: [ self refuse: 'it needs a row for its headers and at least one more' ].
	sheet tables do: [ :each |
		(each area intersects: area) ifTrue: [ self refuse: 'it would cross the table ' , each name printString ] ].
	(sheet mergedAreas anySatisfy: [ :each | each intersects: area ]) ifTrue: [ self refuse: 'a table cannot have merged cells' ].
	sheet filterArea ifNotNil: [ :filter |
		(filter intersects: area) ifTrue: [ self refuse: 'the filter of the sheet uses these cells' ] ].
	sheet
		cellsIn: area
		do: [ :each | (each hasFormula and: [ each formulaObject isArray ]) ifTrue: [ self refuse: ('{1} has an array formula' format: { each reference }) ] ]
]

{ #category : 'private' }
XLSXTableMaker >> checkName [
	"A formula uses the name, so it must not look like a cell, and no other table and no name of the workbook has it."

	((name matchesRegex: '[[:alpha:]_\\][[:alnum:]_.\\]*') and: [ name size < 256 ]) ifFalse: [
		self refuse: 'its name needs a letter first, then letters, digits, dots or underscores' ].
	((XLSXReference from: name ifInvalid: [ nil ]) isNotNil or: [
		 (name matchesRegex: '[rR][0-9]*([cC][0-9]*)?') or: [ name matchesRegex: '[cC][0-9]*' ] ]) ifTrue: [
		self refuse: 'its name is also the one of a cell' ].
	(sheet workbook names anySatisfy: [ :each | each name isSameXLSXNameAs: name ]) ifTrue: [
		self refuse: 'the workbook has this name already' ].
	(self allTables anySatisfy: [ :each | each name isSameXLSXNameAs: name ]) ifTrue: [ self refuse: 'another table has this name' ]
]

{ #category : 'private' }
XLSXTableMaker >> columnNames [
	"The strings of the first row, as the file writes them."

	| names |
	names := (area firstColumn to: area lastColumn) collect: [ :column |
			         | cell value |
			         cell := sheet cellAt: (XLSXReference row: area firstRow column: column).
			         value := cell ifNotNil: [ cell value ].
			         (value isString and: [ value isNotEmpty and: [ cell hasFormula not ] ]) ifFalse: [
				         self refuse: ('the header at {1} has to be a string' format: { (XLSXReference row: area firstRow column: column) }) ].
			         value ].
	(names collect: [ :each | each asLowercase ] as: Set) size = names size ifFalse: [
		self refuse: 'two columns have the same header' ].
	^ names collect: [ :each | XLSXEscapes encode: each ]
]

{ #category : 'editing' }
XLSXTableMaker >> make: aString in: anArea [

	| part names |
	name := aString.
	area := anArea.
	sheet checkIsWorksheet.
	self
		checkName;
		checkArea.
	names := self columnNames.
	part := self addPartWith: names.
	self change: [
			self
				add: ('<{1} r:id="{2}" xmlns:r="{3}"/>' format: {
							 (self prefixed: 'tablePart').
							 (self relationshipTo: part).
							 sheet workbook relationshipNamespace })
				toList: #tableParts ].
	^ sheet tableAdded: part
]

{ #category : 'private' }
XLSXTableMaker >> refuse: aReason [

	XLSXEditError signal: ('The table {1} was not made at {2}: {3}.' format: {
				 name printString.
				 area.
				 aReason })
]

{ #category : 'private' }
XLSXTableMaker >> relationshipTo: aPart [
	"A target that begins with a slash starts from the top of the package."

	^ sheet part relationships addType: 'table' target: '/' , aPart name
]

{ #category : 'private' }
XLSXTableMaker >> sourceWith: names [

	^ String streamContents: [ :stream |
			  stream
			  <<
				  ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?><table xmlns="{1}" id="{2}" name="{3}" displayName="{3}" ref="{4}" totalsRowShown="0"><autoFilter ref="{4}"/><tableColumns count="{5}">'
					   format: {
							   self frame root namespace.
							   self unusedIdentifier.
							   (XLSXXMLWriter escapedAttribute: name).
							   area.
							   names size }).
			  names withIndexDo: [ :each :index |
					  stream << ('<tableColumn id="{1}" name="{2}"/>' format: {
							   index.
							   (XLSXXMLWriter escapedAttribute: each) }) ].
			  stream
			  <<
			  '</tableColumns><tableStyleInfo name="TableStyleMedium2" showFirstColumn="0" showLastColumn="0" showRowStripes="1" showColumnStripes="0"/></table>' ]
]

{ #category : 'private' }
XLSXTableMaker >> unusedIdentifier [

	^ (self allTables inject: 0 into: [ :max :each | max max: (each root integerAt: #id ifAbsent: [ 0 ]) ]) + 1
]
