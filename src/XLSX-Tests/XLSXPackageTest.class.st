"
I test the parts of a package, their content types and the relationships between them. For example, #testUntouchedPartsKeepTheirCompressedBytes edits one part and compares the others.
"
Class {
	#name : 'XLSXPackageTest',
	#superclass : 'TestCase',
	#category : 'XLSX-Tests-Package',
	#package : 'XLSX-Tests',
	#tag : 'Package'
}

{ #category : 'helpers' }
XLSXPackageTest >> bytesWith: associations [

	^ ByteArray streamContents: [ :stream |
			  | writer |
			  writer := XLSXArchiveWriter on: stream.
			  associations do: [ :each | writer addMemberNamed: each key contents: each value utf8Encoded ].
			  writer finish ]
]

{ #category : 'helpers' }
XLSXPackageTest >> package [

	^ XLSXPackage fromBytes: (self bytesWith: {
				   ('[Content_Types].xml'
				    ->
				    '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/Book.xml" ContentType="book"/></Types>').
				   ('_rels/.rels'
				    ->
				    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/book.xml"/></Relationships>').
				   ('xl/book.xml' -> '<book><a/></book>').
				   ('xl/_rels/book.xml.rels'
				    ->
				    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId7" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="../media/one%20picture.png"/><Relationship Id="rId8" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/hyperlink" Target="https://pharo.org/" TargetMode="External"/></Relationships>').
				   ('media/one picture.png' -> 'not really a picture') })
]

{ #category : 'helpers' }
XLSXPackageTest >> reread: aPackage [

	^ XLSXPackage fromBytes: (ByteArray streamContents: [ :stream | aPackage writeOn: stream ])
]

{ #category : 'tests' }
XLSXPackageTest >> testAddsAPart [

	| package id copy |
	package := self package.
	package addPartNamed: 'xl/sheet.xml' contentType: 'sheet' contents: '<sheet/>' utf8Encoded.
	id := (package partNamed: 'xl/book.xml') relationships addType: 'worksheet' target: 'sheet.xml'.
	self assert: id equals: 'rId1'.
	copy := self reread: package.
	self assert: ((copy partNamed: 'xl/book.xml') relationships at: 'rId1') part contents asString equals: '<sheet/>'.
	self assert: (copy partNamed: 'xl/sheet.xml') contentType equals: 'sheet'
]

{ #category : 'tests' }
XLSXPackageTest >> testContentTypes [

	| types |
	types := self package contentTypes.
	self assert: (types typeOf: 'xl/book.xml') equals: 'book'.
	self assert: (types typeOf: 'docProps/app.xml') equals: 'application/xml'.
	self assert: (types typeOf: 'media/one picture.png') isNil
]

{ #category : 'tests' }
XLSXPackageTest >> testContentTypesFollowTheParts [
	"The types are looked up again after each change."

	| package types |
	package := self package.
	types := package contentTypes.
	self assert: (types typeOf: 'xl/new part.xml') equals: 'application/xml'.
	package addPartNamed: 'xl/new part.xml' contentType: 'new' contents: '<a/>' utf8Encoded.
	self assert: (types typeOf: 'XL/New Part.xml') equals: 'new'.
	types setTypeOf: 'xl/new part.xml' to: 'other'.
	self assert: (types typeOf: 'xl/new part.xml') equals: 'other'.
	types removeTypeOf: 'xl/new part.xml'.
	self assert: (types typeOf: 'xl/new part.xml') equals: 'application/xml'
]

{ #category : 'tests' }
XLSXPackageTest >> testErrorNamesThePart [

	| package |
	package := XLSXPackage fromBytes: (self bytesWith: {
				            ('[Content_Types].xml' -> '<Types/>').
				            ('xl/a.xml' -> '<a>') }).
	self
		should: [ (package partNamed: 'xl/a.xml') document ]
		raise: XLSXFormatError
		whoseDescriptionIncludes: 'xl/a.xml'
		description: 'The error says which part is wrong'
]

{ #category : 'tests' }
XLSXPackageTest >> testFollowsRelationships [

	| book |
	book := self package relationships partOfType: 'officeDocument'.
	self assert: book name equals: 'xl/book.xml'.
	self assert: (book relationships partOfType: 'image') name equals: 'media/one picture.png'.
	self assert: (book relationships at: 'rId8') isExternal.
	self assert: (book relationships at: 'rId8') part isNil.
	self assert: (book relationships at: 'rId9') isNil
]

{ #category : 'tests' }
XLSXPackageTest >> testPartsReachableFromAPart [

	| package |
	package := self package.
	self
		assert: ((package partsReachableFrom: (package partNamed: 'xl/book.xml')) collect: [ :each | each name ] as: Array)
		equals: #( 'xl/book.xml' 'media/one picture.png' )
]

{ #category : 'tests' }
XLSXPackageTest >> testReadsAPartInAnotherEncoding [

	| package part accented source |
	accented := String with: (Character value: 233).
	package := XLSXPackage fromBytes: (self bytesWith: { ('[Content_Types].xml' -> '<Types/>') }).
	source := (ZnCharacterEncoder newForEncoding: 'utf-16le') encodeString: ('<a>{1}</a>' format: { accented }).
	part := package addPartNamed: 'xl/a.xml' contents: #[ 16rFF 16rFE ] , source.
	self assert: part document root text equals: accented.
	self deny: part isDocumentEdited.
	part document setText: 'other' , accented of: part document root.
	self assert: (self reread: package) parts last document root text equals: 'other' , accented
]

{ #category : 'tests' }
XLSXPackageTest >> testRefusesOtherDocuments [

	self
		should: [ XLSXPackage fromBytes: (self bytesWith: { ('mimetype' -> 'application/vnd.oasis.opendocument.spreadsheet') }) ]
		raise: XLSXUnsupportedFormatError.
	self should: [ XLSXPackage fromBytes: (self bytesWith: { ('a.txt' -> 'x') }) ] raise: XLSXFormatError
]

{ #category : 'tests' }
XLSXPackageTest >> testRemovesAPart [

	| package copy |
	package := self package.
	package removePart: (package partNamed: 'xl/book.xml').
	copy := self reread: package.
	self assert: (copy partNamed: 'xl/book.xml') isNil.
	self assert: (copy partNamed: 'xl/_rels/book.xml.rels') isNil.
	self assert: (copy contentTypes typeOf: 'xl/book.xml') equals: 'application/xml'
]

{ #category : 'tests' }
XLSXPackageTest >> testUntouchedPartsKeepTheirCompressedBytes [

	| package copy book |
	package := self package.
	book := package partNamed: 'xl/book.xml'.
	book document setAttribute: #b of: (book document root elementNamed: #a) to: 1.
	copy := self reread: package.
	self assert: (copy partNamed: 'xl/book.xml') contents asString equals: '<book><a b="1"/></book>'.
	self assert: (copy parts collect: [ :each | each name ]) equals: (package parts collect: [ :each | each name ]).
	package parts reject: [ :each | each = book ] thenDo: [ :each |
			self deny: each isChanged.
			self assert: (copy partNamed: each name) member compressedContents equals: each member compressedContents ]
]
