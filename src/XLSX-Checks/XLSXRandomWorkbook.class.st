"
I make a workbook at random, and say what another program has to read in it. The same seed gives the same workbook. The script checks/compare_random.py compares the two.

	XLSXRandomWorkbook write: 200 to: '/tmp/random' asFileReference seed: 1
"
Class {
	#name : 'XLSXRandomWorkbook',
	#superclass : 'Object',
	#instVars : [
		'random',
		'workbook',
		'expected'
	],
	#category : 'XLSX-Checks-Checks',
	#package : 'XLSX-Checks',
	#tag : 'Checks'
}

{ #category : 'values' }
XLSXRandomWorkbook class >> dateFormats [

	^ #( 'yyyy-mm-dd' 'dd/mm/yyyy' 'd mmmm yyyy' 'yyyy-mm-dd hh:mm:ss' 'ddd dd mmm' 'm/d/yy h:mm' )
]

{ #category : 'values' }
XLSXRandomWorkbook class >> formulas [

	^ #( '1+1' 'SUM(A1:B3)' 'IF(A1>2,"a & b","<c>")' '$A$1*2' 'NOW()' 'SUM(A:A)' 'A1&" x"' 'ROUND(1/3,2)' )
]

{ #category : 'values' }
XLSXRandomWorkbook class >> numberFormats [

	^ #( 'General' '0' '0.00' '#,##0' '#,##0.00' '0%' '0.00E+00' '# ?/?' '@' '#,##0.00\ "EUR"' '[Red]-0.0;0.0' '"<a & b>" 0'
	     '0000' )
]

{ #category : 'checking' }
XLSXRandomWorkbook class >> write: aNumber to: aFolder seed: aSeed [
	"Write the workbooks 1.xlsx to n.xlsx, each with a file such as 1.json that says what it holds."

	aFolder ensureCreateDirectory.
	1 to: aNumber do: [ :each |
			| maker |
			maker := self new setSeed: aSeed * 100000 + each.
			maker make.
			maker workbook writeTo: aFolder / (each printString , '.xlsx').
			(aFolder / (each printString , '.json'))
				ensureDelete;
				writeStreamDo: [ :stream | STONJSON put: maker expected onStream: stream ] ]
]

{ #category : 'random' }
XLSXRandomWorkbook >> booleanCell [

	| value |
	value := self chance: 50.
	^ {
		  value.
		  'bool'.
		  value printString }
]

{ #category : 'random' }
XLSXRandomWorkbook >> cell [
	"An array: a value, its kind, and its text for the script."

	^ self perform:
		  (self oneOf:
			   #( booleanCell dateCell dateAndTimeCell durationCell errorCell floatCell integerCell stringCell stringCell timeCell ))
]

{ #category : 'random' }
XLSXRandomWorkbook >> cellOrFormula: aPercentage [

	^ (self chance: aPercentage)
		  ifTrue: [ self formula ]
		  ifFalse: [ self cell ]
]

{ #category : 'random' }
XLSXRandomWorkbook >> chance: aPercentage [

	^ (self upTo: 100) <= aPercentage
]

{ #category : 'random' }
XLSXRandomWorkbook >> date [
	"From the first day after the false leap day of 1900."

	^ (Date year: 1900 month: 3 day: 1) addDays: (self upTo: 100000) - 1
]

{ #category : 'random' }
XLSXRandomWorkbook >> dateAndTimeCell [

	| date value |
	date := self date.
	value := DateAndTime
		         year: date year
		         month: date monthIndex
		         day: date dayOfMonth
		         hour: (self upTo: 24) - 1
		         minute: (self upTo: 60) - 1
		         second: (self upTo: 60) - 1.
	^ {
		  value.
		  'date'.
		  (value printString first: 19) }
]

{ #category : 'random' }
XLSXRandomWorkbook >> dateCell [

	| value |
	value := self date.
	^ {
		  value.
		  'date'.
		  (value yyyymmdd , 'T00:00:00') }
]

{ #category : 'random' }
XLSXRandomWorkbook >> durationCell [

	| seconds |
	seconds := self upTo: 1000000.
	^ {
		  (Duration seconds: seconds).
		  'duration'.
		  seconds printString }
]

{ #category : 'random' }
XLSXRandomWorkbook >> errorCell [

	| code |
	code := self oneOf: #( '#N/A' '#DIV/0!' '#REF!' ).
	^ {
		  (XLSXErrorValue code: code).
		  'error'.
		  code }
]

{ #category : 'accessing' }
XLSXRandomWorkbook >> expected [
	"Dictionaries and arrays, for a file of JSON."

	^ expected
]

{ #category : 'random' }
XLSXRandomWorkbook >> floatCell [

	| value |
	value := random next - 0.5 * (10.0 raisedTo: (self upTo: 40) - 20).
	^ {
		  value.
		  'float'.
		  (value asIEEE64BitWord printPaddedWith: $0 to: 16 base: 16) }
]

{ #category : 'random' }
XLSXRandomWorkbook >> formatFor: aKind [
	"The format that the cell gets by itself is the one that shows the value as what it is."

	aKind = 'date' ifTrue: [ ^ self oneOf: self class dateFormats ].
	aKind = 'time' ifTrue: [ ^ self oneOf: #( 'h:mm:ss' 'hh:mm' ) ].
	aKind = 'duration' ifTrue: [ ^ '[h]:mm:ss' ].
	^ self oneOf: self class numberFormats
]

{ #category : 'random' }
XLSXRandomWorkbook >> formula [

	| text |
	text := self oneOf: self class formulas.
	^ {
		  text asXLSXFormula.
		  'formula'.
		  text }
]

{ #category : 'random' }
XLSXRandomWorkbook >> integerCell [

	| value |
	value := (self upTo: (10 raisedTo: (self upTo: 15))) * (self oneOf: #( 1 -1 )).
	^ {
		  value.
		  'int'.
		  value printString }
]

{ #category : 'making' }
XLSXRandomWorkbook >> layOut: aSheet into: aDictionary [

	(self upTo: 4) timesRepeat: [
			| column width |
			column := self oneOf: #( 'A' 'B' 'C' 'D' 'AA' 'XFD' ).
			width := (self upTo: 100) / 2.0.
			aSheet widthOfColumn: column put: width.
			(aDictionary at: 'widths') at: column put: width ].
	(self chance: 50) ifTrue: [
			| rows columns |
			rows := (self upTo: 3) - 1.
			columns := (self upTo: 3) - 1.
			aSheet freezeRows: rows columns: columns.
			rows + columns > 0 ifTrue: [ aDictionary at: 'frozen' put: (XLSXReference row: rows + 1 column: columns + 1) asString ] ].
	(self chance: 40) ifTrue: [
			aSheet filterArea: 'A1:F30'.
			aDictionary at: 'filter' put: 'A1:F30' ].
	(self upTo: 4) - 1 timesRepeat: [
			| address target |
			address := self oneOf: #( 'A1' 'B2' 'C3' 'D4' ).
			target := self oneOf: #( 'https://example.org/?a=1&b=2' 'mailto:someone@example.org' '#A1' '#''Data & more''!B2' ).
			aSheet linkAt: address put: target.
			(aDictionary at: 'links') at: address put: target ]
]

{ #category : 'making' }
XLSXRandomWorkbook >> make [

	expected at: 'sheets' put: ((1 to: (self upTo: 4)) collect: [ :each | self makeSheet: each ] as: Array)
]

{ #category : 'making' }
XLSXRandomWorkbook >> makeSheet: anInteger [

	| sheet says |
	sheet := workbook addSheetNamed: ((self oneOf: #( 'Data {1}' 'It''s {1}' 'A & B <{1}>' '{1}' )) format: { anInteger }).
	says := OrderedDictionary new.
	says
		at: 'name' put: sheet name;
		at: 'merged' put: Array new.
	#( 'cells' 'links' 'widths' 'tables' ) do: [ :each | says at: each put: OrderedDictionary new ].
	(self chance: 30)
		ifTrue: [ self writeRowsOf: sheet into: says ]
		ifFalse: [ self putCellsOf: sheet into: says ].
	self layOut: sheet into: says.
	^ says
]

{ #category : 'making' }
XLSXRandomWorkbook >> makeTableIn: aSheet into: aDictionary [

	| name |
	name := 'Table_' , (workbook sheets flatCollect: [ :each | each tables ]) size printString.
	#( 'L40' 'M40' 'L41' 'M41' ) with: #( 'Name <1>' 'Other & more' 'a' 'b' ) do: [ :address :string |
			aSheet at: address put: string.
			(aDictionary at: 'cells') at: address put: (self says: {
						 nil.
						 'string'.
						 string }) ].
	aSheet addTableNamed: name area: 'L40:M42'.
	(aDictionary at: 'tables') at: name put: 'L40:M42'
]

{ #category : 'making' }
XLSXRandomWorkbook >> noteRow: anArray at: aNumber style: aStyle in: aDictionary [
	"The second column has the style."

	anArray withIndexDo: [ :each :column |
			each ifNotNil: [
					| cell |
					cell := self says: each.
					column = 2 ifTrue: [ cell addAll: aStyle ].
					aDictionary at: (XLSXReference row: aNumber column: column) asString put: cell ] ]
]

{ #category : 'random' }
XLSXRandomWorkbook >> oneOf: aCollection [

	^ aCollection at: (self upTo: aCollection size)
]

{ #category : 'making' }
XLSXRandomWorkbook >> putCellIn: aSheet into: aDictionary [

	| reference cell says |
	reference := XLSXReference row: (self upTo: 30) column: (self upTo: 10).
	cell := self cellOrFormula: 15.
	aSheet
		styleAt: reference put: (workbook styles at: 0);
		at: reference put: cell first.
	says := self says: cell.
	(self chance: 50) ifTrue: [ aSheet styleAt: reference put: (self styleWith: (self formatFor: cell second) into: says) ].
	aDictionary at: reference asString put: says
]

{ #category : 'making' }
XLSXRandomWorkbook >> putCellsOf: aSheet into: aDictionary [
	"The cells are in the columns A to J, in any order. A cell may get a second value."

	(self upTo: 60) timesRepeat: [ self putCellIn: aSheet into: (aDictionary at: 'cells') ].
	(self chance: 50) ifTrue: [ self makeTableIn: aSheet into: aDictionary ].
	(self chance: 40) ifFalse: [ ^ self ].
	aSheet at: 'A50' put: 'over three cells'.
	aSheet mergeArea: 'A50:C50'.
	(aDictionary at: 'cells') at: 'A50' put: (self says: { nil. 'string'. 'over three cells' }).
	aDictionary at: 'merged' put: { 'A50:C50' }
]

{ #category : 'private' }
XLSXRandomWorkbook >> says: anArray [

	| says |
	says := OrderedDictionary new.
	says
		at: 'kind' put: anArray second;
		at: 'value' put: anArray third;
		at: 'format' put: (self usualFormatOf: anArray).
	^ says
]

{ #category : 'initialization' }
XLSXRandomWorkbook >> setSeed: anInteger [

	random := Random seed: anInteger.
	workbook := XLSXWorkbook new.
	expected := OrderedDictionary new
]

{ #category : 'random' }
XLSXRandomWorkbook >> string [
	"Letters, and what the XML and the format treat in their own way."

	| alphabet |
	alphabet := {
		            'abc XYZ 0123'.
		            '<&>"'' ]]>'.
		            (String
			             with: Character tab
			             with: Character lf
			             with: Character cr
			             with: (Character value: 1)).
		            (String
			             with: (Character value: 233)
			             with: (Character value: 8364)
			             with: (Character value: 26085)
			             with: (Character value: 128512)).
		            '_x0041_ _x' }.
	^ String streamContents: [ :stream |
			  (self upTo: 12) timesRepeat: [
					  stream nextPut: (self oneOf: (self oneOf: ((self chance: 60)
									     ifTrue: [ alphabet first: 1 ]
									     ifFalse: [ alphabet ]))) ] ]
]

{ #category : 'random' }
XLSXRandomWorkbook >> stringCell [

	| value |
	value := self string.
	^ {
		  value.
		  'string'.
		  value }
]

{ #category : 'random' }
XLSXRandomWorkbook >> styleWith: aFormat into: aDictionary [
	"A style with a few changes, which the dictionary gets too."

	| style |
	style := (workbook styles at: 0) withNumberFormat: aFormat.
	aDictionary at: 'format' put: aFormat.
	(self chance: 40) ifTrue: [
			style := style withBold.
			aDictionary at: 'bold' put: true ].
	(self chance: 30) ifTrue: [
			style := style withItalic.
			aDictionary at: 'italic' put: true ].
	(self chance: 30) ifTrue: [
			style := style withFillColor: (Color fromHexString: 'FFCC00').
			aDictionary at: 'fill' put: 'FFFFCC00' ].
	(self chance: 30) ifTrue: [
			style := style withFontSize: 14.
			aDictionary at: 'size' put: 14 ].
	(self chance: 30) ifTrue: [
			style := style withHorizontalAlignment: #center.
			aDictionary at: 'horizontal' put: 'center' ].
	(self chance: 20) ifTrue: [
			style := style withBorder: #thin.
			aDictionary at: 'border' put: 'thin' ].
	^ style
]

{ #category : 'random' }
XLSXRandomWorkbook >> timeCell [

	| seconds |
	seconds := (self upTo: 86400) - 1.
	^ {
		  (Time fromSeconds: seconds).
		  'time'.
		  seconds printString }
]

{ #category : 'random' }
XLSXRandomWorkbook >> upTo: anInteger [

	^ random nextInteger: anInteger
]

{ #category : 'random' }
XLSXRandomWorkbook >> usualFormatOf: anArray [

	anArray second = 'date' ifTrue: [ ^ (anArray first asXLSXContentIn: workbook calendar) numberFormat code ].
	anArray second = 'time' ifTrue: [ ^ 'h:mm:ss' ].
	anArray second = 'duration' ifTrue: [ ^ '[h]:mm:ss' ].
	^ 'General'
]

{ #category : 'accessing' }
XLSXRandomWorkbook >> workbook [

	^ workbook
]

{ #category : 'making' }
XLSXRandomWorkbook >> writeRowsOf: aSheet into: aDictionary [
	"The rows are made before, since the block may run more than once."

	| rows style says |
	says := OrderedDictionary new.
	style := self styleWith: 'General' into: says.
	says removeKey: 'format'.
	rows := (1 to: (self upTo: 20)) collect: [ :row |
		        (1 to: (self upTo: 6)) collect: [ :column | (self chance: 20) ifFalse: [ self cellOrFormula: 10 ] ] ].
	aSheet writeRowsWith: [ :stream |
			stream styles: {
					nil.
					style }.
			rows do: [ :row |
					stream nextPut: (row collect: [ :each | each ifNotNil: [ each first ] ]).
					stream skip: 1 ] ].
	rows withIndexDo: [ :row :index |
			self
				noteRow: row
				at: index * 2 - 1
				style: says
				in: (aDictionary at: 'cells') ]
]
