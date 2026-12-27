"
I edit the sheets of checks/make_scale.py, which take long when each cell or each pair of areas is looked at. I print the time and the memory of each edit.
	XLSXScaleCheck on: '/tmp/scale' asFileReference
Each kind of sheet comes in sizes that double. The largest may take three times as long as its size asks for, which leaves room for a busy computer and none for a time that grows with the square of the size. The areas that cover a whole sheet, or cells that no sheet has, must be refused in the time that the others take.
"
Class {
	#name : 'XLSXScaleCheck',
	#superclass : 'Object',
	#instVars : [
		'folder',
		'times'
	],
	#category : 'XLSX-Checks-Checks',
	#package : 'XLSX-Checks',
	#tag : 'Checks'
}

{ #category : 'running' }
XLSXScaleCheck class >> edits [

	^ {
		  ('insert a column' -> [ :sheet | sheet insertColumns: 1 before: 1 ]).
		  ('insert two rows' -> [ :sheet | sheet insertRows: 2 before: 1 ]).
		  ('rename the sheet' -> [ :sheet | sheet workbook renameSheet: sheet to: 'It''s June' ]).
		  ('change a cell' -> [ :sheet |
			   sheet at: 'A1' put: 3.
			   sheet workbook updateResults ]) }
]

{ #category : 'running' }
XLSXScaleCheck class >> on: aFolder [

	^ self new
		  setFolder: aFolder;
		  run
]

{ #category : 'running' }
XLSXScaleCheck >> checkTimesOf: aString from: aSheet to: anotherSheet [
	"A sheet is an association of its kind and its size. Three tenths of a second do not count."

	| short long limit |
	short := times at: {
			         aString.
			         aSheet key.
			         aSheet value }.
	long := times at: {
			        aString.
			        anotherSheet key.
			        anotherSheet value }.
	limit := 300 + (short * 3 * anotherSheet value / aSheet value).
	long > limit ifTrue: [
			self error: ('To {1} takes {2} ms, and the limit is {3} ms' format: {
						 aString.
						 long.
						 limit rounded }) ]
]

{ #category : 'running' }
XLSXScaleCheck >> log: aString [

	Transcript
		show: aString;
		cr;
		flush
]

{ #category : 'running' }
XLSXScaleCheck >> make: anEdit onSheet: aString of: aNumber refused: aBoolean [

	| name reason measure |
	name := '{1}-{2}' format: {
			        aString.
			        aNumber }.
	reason := nil.
	measure := XLSXMeasure of: [
			           | workbook |
			           workbook := XLSXWorkbook fromFile: folder / (name , '.xlsx').
			           [ anEdit value value: workbook sheets first ]
				           on: XLSXEditError
				           do: [ :error | reason := error messageText ].
			           workbook bytes ].
	times
		at: {
				anEdit key.
				aString.
				aNumber }
		put: measure duration asMilliSeconds.
	self log: ('{1}: {2}: {3}{4}' format: {
				 name.
				 anEdit key.
				 measure.
				 (reason ifNil: [ '' ] ifNotNil: [ ', refused: ' , reason ]) }).
	reason isNotNil = aBoolean ifFalse: [ self error: name , ' has the wrong outcome' ].
	measure growth > 200000000 ifTrue: [ self error: name , ' needs too much memory' ]
]

{ #category : 'running' }
XLSXScaleCheck >> run [

	#( 'arrays' 'references' ) do: [ :kind |
			| sizes |
			sizes := self sizesOf: kind.
			self class edits do: [ :edit |
					sizes do: [ :size |
							self
								make: edit
								onSheet: kind
								of: size
								refused: false ].
					self checkTimesOf: edit key from: kind -> sizes first to: kind -> sizes last ] ].
	#( 'huge' 'invalid' ) do: [ :kind |
			| size |
			size := (self sizesOf: kind) first.
			(self class edits first: 2) do: [ :edit |
					self
						make: edit
						onSheet: kind
						of: size
						refused: true.
					self checkTimesOf: edit key from: 'arrays' -> size to: kind -> size ] ]
]

{ #category : 'running' }
XLSXScaleCheck >> setFolder: aFolder [

	folder := aFolder.
	times := Dictionary new
]

{ #category : 'running' }
XLSXScaleCheck >> sizesOf: aString [

	^ ((folder filesMatching: aString , '-*.xlsx') collect: [ :each | (each basenameWithoutExtension copyAfter: $-) asNumber ])
		  sorted
]
