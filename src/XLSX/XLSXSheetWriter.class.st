"
I write a sheet that was edited. The bytes of the rows and the cells that nobody changed are copied, and the others are written again, each with what the file says of it that the edit does not concern.

	XLSXSheetWriter write: sheet on: binaryStream
"
Class {
	#name : 'XLSXSheetWriter',
	#superclass : 'Object',
	#instVars : [
		'sheet',
		'writer',
		'source',
		'prefix'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'writing' }
XLSXSheetWriter class >> write: aSheet on: aBinaryStream [

	| writer |
	writer := XLSXXMLWriter on: aBinaryStream.
	(self new setSheet: aSheet writer: writer) write.
	writer flush
]

{ #category : 'private' }
XLSXSheetWriter >> documentOn: aByteArray [

	^ XLSXDocument on: aByteArray limits: sheet workbook package limits source: sheet part name
]

{ #category : 'writing' }
XLSXSheetWriter >> extendSpansOf: aRow in: aDocument [
	"The spans tell Excel which columns the row uses. They have to hold them all."

	| ends first last cells |
	ends := ((aDocument root attributeAt: #spans) ifNil: [ ^ self ]) substrings: ': '.
	cells := aRow cellsToWrite ifEmpty: [ ^ self ].
	ends := (ends collect: [ :each | each asInteger ]) copyWithout: nil.
	first := cells first column.
	last := cells last column.
	aRow columnShifts ifEmpty: [
			ends size = 2 ifFalse: [ ^ self ].
			first := first min: ends first.
			last := last max: ends second ].
	ends asArray = {
		first.
		last } ifTrue: [ ^ self ].
	aDocument setAttribute: #spans of: aDocument root to: ('{1}:{2}' format: {
				 first.
				 last })
]

{ #category : 'private' }
XLSXSheetWriter >> has: aDocument resultOf: aCell [
	"The text of a number may be another one for the same number."

	| element |
	element := (aDocument root elementNamed: #v) ifNil: [ ^ false ].
	(aDocument root attributeAt: #t ifAbsent: [ 'n' ]) = aCell type ifFalse: [ ^ false ].
	element text = aCell text ifTrue: [ ^ true ].
	^ aCell type == #n and: [ (XLSXNumberParser numberFrom: element text) = aCell number ]
]

{ #category : 'private' }
XLSXSheetWriter >> hasSource: aString at: anOffset [
	"The string has only ASCII characters."

	anOffset + aString size > source size ifTrue: [ ^ false ].
	1 to: aString size do: [ :index | (aString at: index) charCode = (source at: anOffset + index) ifFalse: [ ^ false ] ].
	^ true
]

{ #category : 'writing' }
XLSXSheetWriter >> moveCell: aCell with: aSplicer [
	"Give the cell its new address and copy the rest. This is quick, but only for a cell whose address is its first attribute, as most programs write it. Answer whether it was so."

	| tag start stop |
	tag := '<{1}c r="' format: { prefix }.
	start := aCell row start + aCell start.
	(self hasSource: tag at: start) ifFalse: [ ^ false ].
	start := start + tag size.
	stop := source indexOf: $" asInteger startingAt: start + 1.
	aSplicer copyTo: start.
	writer nextPutAll: aCell reference asString.
	aSplicer skipTo: stop - 1.
	^ true
]

{ #category : 'testing' }
XLSXSheetWriter >> needsSpaces: aString [

	^ aString isNotEmpty and: [ aString first isSeparator or: [ aString last isSeparator or: [ aString includes: Character lf ] ] ]
]

{ #category : 'private' }
XLSXSheetWriter >> remove: names in: aDocument [

	aDocument root elements select: [ :each | names includes: each name ] thenDo: [ :each | aDocument removeElement: each ]
]

{ #category : 'private' }
XLSXSheetWriter >> removeAttributes: names in: aDocument [

	names do: [ :each | aDocument removeAttribute: each of: aDocument root ]
]

{ #category : 'private' }
XLSXSheetWriter >> removeResultIn: aDocument [

	self remove: #( v is ) in: aDocument.
	self removeAttributes: #( vm ) in: aDocument
]

{ #category : 'private' }
XLSXSheetWriter >> replaceContentIn: aDocument of: aCell [
	"Other elements of the cell, which this library does not know, stay."

	| root content |
	root := aDocument root.
	self remove: #( f v is ) in: aDocument.
	self removeAttributes: #( cm vm ) in: aDocument.
	aCell type == #n
		ifTrue: [ aDocument removeAttribute: #t of: root ]
		ifFalse: [ aDocument setAttribute: #t of: root to: aCell type ].
	content := (XLSXXMLWriter bytesFrom: [ :stream | self writeContentOf: aCell on: stream ]) utf8Decoded.
	content ifEmpty: [ ^ self ].
	root isEmptyElement
		ifTrue: [ aDocument add: content to: root ]
		ifFalse: [ aDocument insert: content at: root contentStart ]
]

{ #category : 'private' }
XLSXSheetWriter >> replaceFormulaIn: aDocument of: aCell [
	"The other attributes of the formula stay."

	| element formula |
	formula := aCell formulaObject.
	element := aDocument root elementNamed: #f.
	aDocument setText: formula text of: element.
	formula kind == #normal
		ifTrue: [ #( t ref si ) do: [ :each | aDocument removeAttribute: each of: element ] ]
		ifFalse: [
				formula area
					ifNil: [ aDocument removeAttribute: #ref of: element ]
					ifNotNil: [ :area | aDocument setAttribute: #ref of: element to: area ] ]
]

{ #category : 'private' }
XLSXSheetWriter >> replaceResultIn: aDocument of: aCell [
	"The formula and what this library does not know stay as they are. So does a result that is the same as in the file."

	(aCell text isNotNil and: [ self has: aDocument resultOf: aCell ]) ifTrue: [ ^ self ].
	self removeResultIn: aDocument.
	aCell type == #n
		ifTrue: [ self removeAttributes: #( t ) in: aDocument ]
		ifFalse: [ aDocument setAttribute: #t of: aDocument root to: aCell type ].
	aCell text ifNil: [ ^ self ].
	aDocument
		add: (XLSXXMLWriter bytesFrom: [ :stream | self writeTextOf: aCell on: stream ]) utf8Decoded
		to: aDocument root
		before: #( extLst )
]

{ #category : 'initialization' }
XLSXSheetWriter >> setSheet: aSheet writer: aWriter [

	sheet := aSheet.
	writer := aWriter.
	source := aSheet source.
	prefix := ''
]

{ #category : 'private' }
XLSXSheetWriter >> splicerFrom: anOffset removed: ranges [

	^ XLSXSplicer new
		  setBytes: source
		  writer: writer
		  from: anOffset
		  removed: ranges
]

{ #category : 'writing' }
XLSXSheetWriter >> write [

	| document data |
	document := sheet frameToWrite.
	document root prefix ifNotNil: [ :string | prefix := string , ':' ].
	data := document root elementNamed: #sheetData.
	data isEmptyElement ifTrue: [ ^ writer nextPutBytes: document bytes ].
	writer nextPutBytes: document bytes from: 1 to: data contentStart.
	self writeRows.
	writer nextPutBytes: document bytes from: data contentStop + 1 to: document bytes size
]

{ #category : 'private' }
XLSXSheetWriter >> writeAttribute: aString value: aValue [

	writer
		nextPutAll: aString;
		nextPutAttribute: aValue;
		nextPutAll: '"'
]

{ #category : 'rows' }
XLSXSheetWriter >> writeCellAt: anAddress style: anInteger content: aContent [
	"The content is a cell or an XLSXContent."

	self writeStart: 'c'.
	writer
		nextPutAll: ' r="';
		nextPutAll: anAddress;
		nextPutAll: '"'.
	anInteger = 0 ifFalse: [
			writer
				nextPutAll: ' s="';
				print: anInteger;
				nextPutAll: '"' ].
	aContent type == #n ifFalse: [
			writer
				nextPutAll: ' t="';
				nextPutAll: aContent type;
				nextPutAll: '"' ].
	aContent isEmpty ifTrue: [ ^ writer nextPutAll: '/>' ].
	writer nextPutAll: '>'.
	self writeContentOf: aContent on: writer.
	self writeEnd: 'c'
]

{ #category : 'writing' }
XLSXSheetWriter >> writeChangedCell: aCell [
	"A cell without an address in the file follows the one before it, which another column does not."

	| start document changes |
	start := aCell row start.
	document := self documentOn: (source copyFrom: start + aCell start + 1 to: start + aCell stop).
	changes := aCell changes.
	document edit: [
			aCell row hasNewAddresses ifTrue: [ document setAttribute: #r of: document root to: aCell reference ].
			(changes includes: #style) ifTrue: [ document setAttribute: #s of: document root to: aCell styleIndex ].
			(changes includes: #value)
				ifTrue: [ self replaceContentIn: document of: aCell ]
				ifFalse: [
						(changes includes: #result) ifTrue: [ self replaceResultIn: document of: aCell ].
						(changes includes: #formula) ifTrue: [ self replaceFormulaIn: document of: aCell ] ] ].
	writer nextPutBytes: document bytes
]

{ #category : 'writing' }
XLSXSheetWriter >> writeChangedRow: aRow [

	| splicer last cells |
	cells := aRow cellsToWrite.
	aRow contentStart = aRow stop ifTrue: [
			self writeTagOf: aRow isEmpty: cells isEmpty.
			cells ifEmpty: [ ^ self ].
			cells do: [ :each | self writeNewCell: each ].
			^ self writeEnd: 'row' ].
	self writeTagOf: aRow isEmpty: false.
	last := aRow contentStart.
	splicer := self splicerFrom: last removed: aRow removedRanges.
	cells do: [ :each |
			each isNew
				ifTrue: [
						splicer copyTo: last.
						self writeNewCell: each ]
				ifFalse: [
						(each changes isEmpty and: [ aRow hasNewAddresses not or: [ self moveCell: each with: splicer ] ]) ifFalse: [
								splicer copyTo: aRow start + each start.
								self writeChangedCell: each.
								splicer skipTo: aRow start + each stop ].
						last := aRow start + each stop ] ].
	splicer copyTo: aRow stop
]

{ #category : 'writing' }
XLSXSheetWriter >> writeContentOf: aCell on: aWriter [

	aCell hasFormula ifTrue: [
			self writeStart: 'f' on: aWriter.
			aWriter
				nextPutAll: '>';
				nextPutText: aCell formula.
			self writeEnd: 'f' on: aWriter ].
	aCell text ifNil: [ ^ self ].
	aCell type == #inlineStr
		ifTrue: [ self writeString: aCell text on: aWriter ]
		ifFalse: [ self writeTextOf: aCell on: aWriter ]
]

{ #category : 'private' }
XLSXSheetWriter >> writeEnd: aName [

	self writeEnd: aName on: writer
]

{ #category : 'private' }
XLSXSheetWriter >> writeEnd: aName on: aWriter [

	aWriter
		nextPutAll: '</';
		nextPutAll: prefix;
		nextPutAll: aName;
		nextPutAll: '>'
]

{ #category : 'rows' }
XLSXSheetWriter >> writeEndOfRow [

	self writeEnd: 'row'
]

{ #category : 'rows' }
XLSXSheetWriter >> writeNewCell: aCell [

	self writeCellAt: aCell reference asString style: aCell styleIndex content: aCell
]

{ #category : 'writing' }
XLSXSheetWriter >> writeNewRow: aRow [

	self writeStart: 'row'.
	self writeAttribute: ' r="' value: aRow number printString.
	aRow attributes do: [ :each | self writeAttribute: (' {1}="' format: { each key }) value: each value ].
	aRow cells ifEmpty: [ ^ writer nextPutAll: '/>' ].
	writer nextPutAll: '>'.
	aRow cells do: [ :each | self writeNewCell: each ].
	self writeEnd: 'row'
]

{ #category : 'writing' }
XLSXSheetWriter >> writeRows [

	| splicer last |
	sheet rowSource ifNotNil: [ :block | ^ self writeRowsWith: block ].
	last := sheet contentStart.
	splicer := self splicerFrom: last removed: sheet removedRanges.
	sheet rows do: [ :row |
			row isNew
				ifTrue: [
						splicer copyTo: last.
						self writeNewRow: row ]
				ifFalse: [
						row isChanged ifTrue: [
								splicer copyTo: row start.
								self writeChangedRow: row.
								splicer skipTo: row stop ].
						last := row stop ] ].
	splicer copyTo: sheet contentStop
]

{ #category : 'rows' }
XLSXSheetWriter >> writeRowsWith: aBlock [

	aBlock value: (XLSXRowStream new setSheet: sheet writer: self)
]

{ #category : 'private' }
XLSXSheetWriter >> writeStart: aName [

	self writeStart: aName on: writer
]

{ #category : 'private' }
XLSXSheetWriter >> writeStart: aName on: aWriter [
	"The element is not closed, so that attributes may follow."

	aWriter
		nextPutAll: '<';
		nextPutAll: prefix;
		nextPutAll: aName
]

{ #category : 'rows' }
XLSXSheetWriter >> writeStartOfRow: anInteger [

	self writeStart: 'row'.
	writer
		nextPutAll: ' r="';
		print: anInteger;
		nextPutAll: '">'
]

{ #category : 'writing' }
XLSXSheetWriter >> writeString: aString on: aWriter [
	"The spaces at the ends of a string count only when the text says so."

	self writeStart: 'is' on: aWriter.
	aWriter nextPutAll: '>'.
	self writeStart: 't' on: aWriter.
	(self needsSpaces: aString) ifTrue: [ aWriter nextPutAll: ' xml:space="preserve"' ].
	aWriter
		nextPutAll: '>';
		nextPutText: aString.
	self
		writeEnd: 't' on: aWriter;
		writeEnd: 'is' on: aWriter
]

{ #category : 'private' }
XLSXSheetWriter >> writeTagOf: aRow isEmpty: aBoolean [
	"Write the start tag of the row. It is read as an empty element, so that only the attributes that changed are written again."

	| stop document |
	stop := aRow contentStart = aRow stop
		        ifTrue: [ aRow contentStart - 2 ]
		        ifFalse: [ aRow contentStart - 1 ].
	document := self documentOn: (source copyFrom: aRow start + 1 to: stop) , '/>' asByteArray.
	document edit: [
			aRow isMoved ifTrue: [ document setAttribute: #r of: document root to: aRow number ].
			aRow changedAttributes do: [ :each |
					(aRow attributeAt: each)
						ifNil: [ document removeAttribute: each of: document root ]
						ifNotNil: [ :value | document setAttribute: each of: document root to: value ] ].
			self extendSpansOf: aRow in: document ].
	aBoolean ifTrue: [ ^ writer nextPutBytes: document bytes ].
	writer nextPutBytes: document bytes from: 1 to: document bytes size - 2.
	writer nextPutAll: '>'
]

{ #category : 'private' }
XLSXSheetWriter >> writeTextOf: aCell on: aWriter [

	self writeStart: 'v' on: aWriter.
	aWriter
		nextPutAll: '>';
		nextPutText: aCell text.
	self writeEnd: 'v' on: aWriter
]
