"
I plan what becomes of the columns of a table when columns of its sheet come or go. A new column in the middle of a table gets a header, since a table has one for each of its columns. A column can go only when nothing else names it: no formula, no slicer and no pivot table.

	(XLSXTableShift plan: plan table: table) run
"
Class {
	#name : 'XLSXTableShift',
	#superclass : 'Object',
	#instVars : [
		'plan',
		'shift',
		'table'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'instance creation' }
XLSXTableShift class >> plan: aPlan table: aTable [

	^ self new setPlan: aPlan table: aTable
]

{ #category : 'planning' }
XLSXTableShift >> addColumns: count before: aColumn [
	"Each gets a name that no other column has, as Excel gives it."

	| document list next names identifier |
	document := table part document.
	list := table root elementNamed: #tableColumns.
	names := self unusedNames: count.
	identifier := (table columnElements collect: [ :each | each integerAt: #id ifAbsent: [ 0 ] ]) max.
	next := table columnElements at: aColumn - table area firstColumn + 1.
	plan
		edit: document with: [
				document
					insert: (String streamContents: [ :stream |
									 names withIndexDo: [ :each :index |
												 stream << ('<{1} id="{2}" name="{3}"/>' format: {
																  (document prefixed: 'tableColumn').
																  (identifier + index).
																  each }) ] ])
					at: next start ];
		set: #count
		of: list
		to: table columnElements size + count
		in: document.
	table hasHeaders ifTrue: [ plan performLast: [ self writeHeaders: names from: aColumn ] ]
]

{ #category : 'planning' }
XLSXTableShift >> checkUsersOf: elements [
	"The formulas are looked at with all the others. See XLSXRemoval>>#word:in:."

	| identifiers |
	identifiers := elements collect: [ :each | each integerAt: #id ].
	plan partsWithType: 'slicerCache' do: [ :part |
			part document root withAllElementsDo: [ :each |
					(each name == #tableSlicerCache and: [
						 (each integerAt: #tableId) = (table root integerAt: #id) and: [ identifiers includes: (each integerAt: #column) ] ])
						ifTrue: [ plan refuse: ('a slicer uses a column of the table {1}' format: { table name printString }) ] ] ].
	plan partsWithType: 'pivotCacheDefinition+xml' do: [ :part |
			part document root withAllElementsDo: [ :each |
					(each name == #worksheetSource and: [ (each attributeAt: #name ifAbsent: [ '' ]) isSameXLSXNameAs: table name ]) ifTrue: [
						plan refuse: ('a pivot table counts the columns of the table {1}' format: { table name printString }) ] ] ]
]

{ #category : 'accessing' }
XLSXTableShift >> lostColumns [

	^ table columnElements withIndexSelect: [ :each :index | (shift placeOf: table area firstColumn + index - 1) isNil ]
]

{ #category : 'planning' }
XLSXTableShift >> run [

	(shift area: table area) ifNil: [ plan refuse: ('the table {1} would have no columns left' format: { table name printString }) ].
	(shift splits: table area) ifFalse: [ ^ self ].
	table isFilledByExcel ifTrue: [
		plan refuse: ('Excel fills the table {1} from another source, which has the same columns' format: { table name printString }) ].
	self lostColumns ifNotEmpty: [ :lost | self checkUsersOf: lost ].
	shift planColumnsOf: self
]

{ #category : 'initialization' }
XLSXTableShift >> setPlan: aPlan table: aTable [

	plan := aPlan.
	shift := plan shift.
	table := aTable
]

{ #category : 'private' }
XLSXTableShift >> unusedNames: count [

	| used names number |
	used := table columnNames collect: [ :each | each asLowercase ] as: Set.
	names := OrderedCollection new.
	number := 0.
	[ names size < count ] whileTrue: [
			number := number + 1.
			(used includes: 'column' , number printString) ifFalse: [ names add: 'Column' , number printString ] ].
	^ names
]

{ #category : 'running' }
XLSXTableShift >> writeHeaders: names from: aColumn [
	"The cell and the table have to say the same."

	names withIndexDo: [ :each :index |
			(table sheet cellToEditAt: (XLSXReference row: table area firstRow column: aColumn + index - 1)) takeContent:
				(XLSXContent string: each) ]
]
