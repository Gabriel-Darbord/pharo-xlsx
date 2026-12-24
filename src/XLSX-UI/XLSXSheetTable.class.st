"
I show the first rows of a sheet as a table of Spec, for the inspector. A cell shows its value, or its formula when the file has no value for it.

	(XLSXWorkbook fromFile: 'sales.xlsx' asFileReference) inspect.
	(XLSXSheetTable on: aSheet) tableIn: aPresenter
"
Class {
	#name : 'XLSXSheetTable',
	#superclass : 'Object',
	#instVars : [
		'sheet',
		'rows',
		'hasMoreRows'
	],
	#category : 'XLSX-UI',
	#package : 'XLSX-UI'
}

{ #category : 'accessing' }
XLSXSheetTable class >> maximumColumns [

	^ 100
]

{ #category : 'accessing' }
XLSXSheetTable class >> maximumRows [
	"More rows would make the inspector slow to open."

	^ 10000
]

{ #category : 'instance creation' }
XLSXSheetTable class >> on: aSheet [

	^ self new setSheet: aSheet
]

{ #category : 'accessing' }
XLSXSheetTable >> hasMoreRows [

	self rows.
	^ hasMoreRows
]

{ #category : 'accessing' }
XLSXSheetTable >> lastColumn [

	^ self rows inject: 0 into: [ :max :each | each cells ifEmpty: [ max ] ifNotEmpty: [ :cells | max max: cells last column ] ]
]

{ #category : 'accessing' }
XLSXSheetTable >> note [
	"What the table leaves out, or nil."

	self hasMoreRows ifTrue: [ ^ 'The first {1} rows of the sheet.' format: { self rows size } ].
	self lastColumn > self numberOfColumns ifTrue: [
			^ 'The first {1} columns of the sheet, which has {2}.' format: {
					  self numberOfColumns.
					  self lastColumn } ].
	^ nil
]

{ #category : 'accessing' }
XLSXSheetTable >> numberOfColumns [
	"The columns to show, from A to the last one with a cell in these rows."

	^ self lastColumn min: self class maximumColumns
]

{ #category : 'presenting' }
XLSXSheetTable >> presentIn: aPresenter [
	"The table, with a line above it when something is left out."

	| table |
	sheet rowSource ifNotNil: [ ^ aPresenter newLabel label: 'The rows of this sheet are made when the workbook is written.' ].
	table := self tableIn: aPresenter.
	^ self note ifNil: [ table ] ifNotNil: [ :note |
			  aPresenter newPresenter
				  layout: (SpBoxLayout newTopToBottom
						   add: (aPresenter newLabel label: note) expand: false;
						   add: table;
						   yourself);
				  yourself ]
]

{ #category : 'private' }
XLSXSheetTable >> readRows [

	rows := OrderedCollection new.
	hasMoreRows := false.
	sheet rowsDo: [ :each |
			rows size = self class maximumRows ifTrue: [
					hasMoreRows := true.
					^ self ].
			rows add: each ]
]

{ #category : 'accessing' }
XLSXSheetTable >> rows [
	"The first rows that the sheet has. Reading stops there, so a large sheet opens as fast as a small one."

	rows ifNil: [ self readRows ].
	^ rows
]

{ #category : 'initialization' }
XLSXSheetTable >> setSheet: aSheet [

	sheet := aSheet
]

{ #category : 'presenting' }
XLSXSheetTable >> tableIn: aPresenter [

	| table |
	table := aPresenter newTable
		         addStyle: 'stList';
		         beResizable;
		         items: self rows;
		         addColumn: ((SpStringTableColumn title: '' evaluated: [ :row | row number asString ])
				          width: 60;
				          yourself).
	1 to: self numberOfColumns do: [ :column |
			table addColumn:
				(SpStringTableColumn title: (XLSXReference nameOfColumn: column) evaluated: [ :row | self textIn: row at: column ]) ].
	^ table
]

{ #category : 'accessing' }
XLSXSheetTable >> textIn: aRow at: aColumn [

	| cell |
	cell := (aRow cellAt: aColumn) ifNil: [ ^ '' ].
	^ cell value
		  ifNil: [
				  cell hasFormula
					  ifTrue: [ '=' , cell formula ]
					  ifFalse: [ '' ] ]
		  ifNotNil: [ :value | self textOf: value in: cell ]
]

{ #category : 'private' }
XLSXSheetTable >> textOf: aValue in: aCell [
	"A date without a time shows its day only."

	| text |
	text := aValue asString.
	(aValue isString or: [ aCell style numberFormat isDate not ]) ifTrue: [ ^ text ].
	^ (text copyReplaceAll: 'T00:00:00+00:00' with: '') copyReplaceAll: '+00:00' with: ''
]
