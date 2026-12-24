"
I read and write the rows of a sheet as dictionaries. The first row with values gives the keys.

	(XLSXRecords of: sheet) addAll: { { 'Name' -> 'Ada'. 'Born' -> 1815 } asDictionary }
"
Class {
	#name : 'XLSXRecords',
	#superclass : 'XLSXSheetPart',
	#category : 'XLSX-Layout',
	#package : 'XLSX',
	#tag : 'Layout'
}

{ #category : 'writing' }
XLSXRecords >> addAll: dictionaries [

	| columns row |
	dictionaries ifEmpty: [ ^ self ].
	columns := self columnsFor: dictionaries.
	row := sheet lastRowWithValues.
	dictionaries do: [ :each |
			row := row + 1.
			each keysAndValuesDo: [ :key :value |
				value ifNotNil: [ sheet at: (XLSXReference row: row column: (columns at: key asString)) put: value ] ] ]
]

{ #category : 'reading' }
XLSXRecords >> arrays [
	"A cell far away would make an array that fills the memory."

	| found width height |
	found := self rowsWithValues.
	found ifEmpty: [ ^ #(  ) ].
	width := found inject: 0 into: [ :max :each | max max: each value size ].
	height := found last key.
	width * height > self maximumSize ifTrue: [
			XLSXValueError signal:
				('The sheet {1} has {2} rows and {3} columns, which is too large for arrays. Use #rowsDo: instead.' format: {
						 sheet name printString.
						 height.
						 width }) ].
	^ Array new: height streamContents: [ :stream |
			  found do: [ :each |
					  [ stream position < (each key - 1) ] whileTrue: [ stream nextPut: (Array new: width) ].
					  stream nextPut: (each value forceTo: width paddingWith: nil) ] ]
]

{ #category : 'private' }
XLSXRecords >> columnsFor: dictionaries [
	"The column of each key. A new key has no place in a sheet that has names already."

	| columns keys isNew |
	isNew := sheet lastRowWithValues = 0.
	columns := isNew
		           ifTrue: [ OrderedDictionary new ]
		           ifFalse: [ self columnsOfSheet ].
	keys := OrderedCollection new.
	dictionaries do: [ :each |
			each keysDo: [ :key |
					columns at: key asString ifAbsent: [
							isNew ifFalse: [
									XLSXValueError signal: ('The sheet {1} has no column with the name {2}.' format: {
												 sheet name printString.
												 key printString }) ].
							keys add: key asString.
							columns at: key asString put: keys size ] ] ].
	isNew ifTrue: [ sheet addRow: keys ].
	^ columns
]

{ #category : 'private' }
XLSXRecords >> columnsOfSheet [

	| columns row |
	columns := OrderedDictionary new.
	row := sheet rows detect: [ :each | each cells anySatisfy: [ :cell | cell isEmpty not ] ].
	(self keysFrom: row values) withIndexDo: [ :each :column | each ifNotNil: [ columns at: each put: column ] ].
	^ columns
]

{ #category : 'reading' }
XLSXRecords >> dictionaries [

	| found keys |
	found := self rowsWithValues.
	found ifEmpty: [ ^ #(  ) ].
	keys := self keysFrom: found first value.
	^ found allButFirst collect: [ :row |
			  | dictionary |
			  dictionary := OrderedDictionary new.
			  row value size > keys size ifTrue: [ self signalNoKeyAt: row key column: row value size ].
			  keys withIndexDo: [ :key :column |
					  | value |
					  value := row value at: column ifAbsent: [ nil ].
					  key ifNil: [ value ifNotNil: [ self signalNoKeyAt: row key column: column ] ] ifNotNil: [ dictionary at: key put: value ] ].
			  dictionary ]
]

{ #category : 'private' }
XLSXRecords >> keysFrom: values [
	"The names of the columns, which must be different so that no value replaces another one."

	| keys names |
	keys := values collect: [ :each | each ifNotNil: [ each asString ] ].
	names := keys asBag.
	keys detect: [ :each | each isNotNil and: [ (names occurrencesOf: each) > 1 ] ] ifFound: [ :each |
			XLSXValueError signal: ('Two columns of the sheet {1} have the name {2}.' format: {
						 sheet name printString.
						 each printString }) ].
	^ keys
]

{ #category : 'private' }
XLSXRecords >> maximumSize [
	"In cells."

	^ 20000000
]

{ #category : 'private' }
XLSXRecords >> rowsWithValues [
	"The numbers of the rows with their values, without the empty rows and the empty cells at the ends."

	^ Array streamContents: [ :stream |
			  sheet rowsDo: [ :row |
					  | values last |
					  values := row values.
					  last := values findLast: [ :each | each isNotNil ].
					  last > 0 ifTrue: [ stream nextPut: row number -> (values first: last) ] ] ]
]

{ #category : 'errors' }
XLSXRecords >> signalNoKeyAt: aRow column: aColumn [
	"A value without a key would be lost."

	XLSXValueError signal: ('{1} of the sheet {2} has a value, but its column has no name in the first row.' format: {
				 (XLSXReference row: aRow column: aColumn).
				 sheet name printString })
]
