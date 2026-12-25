"
I am a small workbook that a test writes in XML.

    XLSXBookFixture new
        rows: '<row r=""1""><c r=""A1""><v>1</v></c></row>';
        workbook
"
Class {
	#name : 'XLSXBookFixture',
	#superclass : 'Object',
	#instVars : [
		'sheets',
		'sharedStrings',
		'styles',
		'prologue',
		'epilogue',
		'parts',
		'mainType',
		'types'
	],
	#category : 'XLSX-Tests-Fixtures',
	#package : 'XLSX-Tests',
	#tag : 'Fixtures'
}

{ #category : 'private' }
XLSXBookFixture >> allParts [

	| all |
	all := OrderedCollection new.
	all
		add: '[Content_Types].xml' -> self contentTypes;
		add: '_rels/.rels' -> (self relationships: { ('officeDocument' -> 'xl/workbook.xml') });
		add: 'xl/workbook.xml' -> self workbookXML;
		add: 'xl/_rels/workbook.xml.rels' -> (self relationships: self workbookRelationships).
	sheets doWithIndex: [ :each :index |
		all add: ('xl/worksheets/sheet{1}.xml' format: { index }) -> (self element: 'worksheet' with: each last) ].
	sharedStrings ifNotNil: [ all add: 'xl/sharedStrings.xml' -> (self element: 'sst' with: sharedStrings) ].
	styles ifNotNil: [ all add: 'xl/styles.xml' -> (self element: 'styleSheet' with: styles) ].
	^ all
]

{ #category : 'accessing' }
XLSXBookFixture >> bytes [

	^ ByteArray streamContents: [ :stream |
			  | writer replaced |
			  writer := XLSXArchiveWriter on: stream.
			  replaced := parts collect: [ :each | each key ].
			  self allParts , parts
				  reject: [ :each | (replaced includes: each key) and: [ (parts includes: each) not ] ]
				  thenDo: [ :each | writer addMemberNamed: each key contents: each value utf8Encoded ].
			  writer finish ]
]

{ #category : 'private' }
XLSXBookFixture >> contentTypes [

	| overrides |
	overrides := OrderedCollection with: 'xl/workbook.xml' -> mainType.
	sheets withIndexDo: [ :each :index |
		overrides add: ('xl/worksheets/sheet{1}.xml' format: { index }) -> 'openxmlformats-officedocument.spreadsheetml.worksheet+xml' ].
	overrides addAll: types.
	^ '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/>{1}</Types>'
		  format: { (String streamContents: [ :stream |
					   overrides do: [ :each |
							   stream << ('<Override PartName="/{1}" ContentType="{2}"/>' format: {
									    each key.
									    ((each value includes: $/)
										     ifTrue: [ each value ]
										     ifFalse: [ 'application/vnd.' , each value ]) }) ] ]) }
]

{ #category : 'private' }
XLSXBookFixture >> element: aName with: aString [

	^ '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><{1} xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">{2}</{1}>'
		  format: {
				  aName.
				  aString }
]

{ #category : 'accessing' }
XLSXBookFixture >> epilogue: aString [
	"What the workbook says after its sheets."

	epilogue := aString
]

{ #category : 'writing' }
XLSXBookFixture >> formats: codes [
	"The style n, counted from 1, has the number format n."

	self styles:
		('<numFmts count="{1}">{2}</numFmts><fonts count="1"><font/></fonts><fills count="1"><fill/></fills><borders count="1"><border/></borders><cellXfs count="{3}"><xf numFmtId="0"/>{4}</cellXfs>'
			 format: {
					 codes size.
					 (String streamContents: [ :stream |
							  codes doWithIndex: [ :each :index |
									  stream << ('<numFmt numFmtId="{1}" formatCode="{2}"/>' format: {
											   (index + 163).
											   (XLSXXMLWriter escapedAttribute: each) }) ] ]).
					 (codes size + 1).
					 (String streamContents: [ :stream |
						  codes doWithIndex: [ :each :index | stream << ('<xf numFmtId="{1}" applyNumberFormat="1"/>' format: { (index + 163) }) ] ]) })
]

{ #category : 'initialization' }
XLSXBookFixture >> initialize [

	super initialize.
	sheets := OrderedCollection new.
	parts := OrderedCollection new.
	types := OrderedCollection new.
	mainType := 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml'.
	prologue := epilogue := ''
]

{ #category : 'accessing' }
XLSXBookFixture >> mainType: aString [

	mainType := aString
]

{ #category : 'writing' }
XLSXBookFixture >> part: aName contents: aString [
	"Add any other part, such as xl/worksheets/_rels/sheet1.xml.rels, or replace one of mine. The type of a new part is the one of XML."

	parts add: aName -> aString
]

{ #category : 'accessing' }
XLSXBookFixture >> part: aName type: aType contents: aString [
	"The type is the end of the content type, after application/vnd."

	types add: aName -> aType.
	self part: aName contents: aString
]

{ #category : 'accessing' }
XLSXBookFixture >> prologue: aString [
	"What the workbook says before its sheets."

	prologue := aString
]

{ #category : 'private' }
XLSXBookFixture >> relationships: associations [

	^ '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">{1}</Relationships>' format:
		  { (String streamContents: [ :stream |
				   associations doWithIndex: [ :each :index |
						   stream
						   <<
							   ('<Relationship Id="rId{1}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/{2}" Target="{3}"/>'
								    format: {
										    index.
										    each key.
										    each value }) ] ]) }
]

{ #category : 'accessing' }
XLSXBookFixture >> relationshipsOfSheet: anIndex are: associations [
	"Each association goes from the type of a relationship to its target."

	self part: ('xl/worksheets/_rels/sheet{1}.xml.rels' format: { anIndex }) contents: (self relationships: associations)
]

{ #category : 'writing' }
XLSXBookFixture >> rows: aString [
	"Add a sheet with these rows. The first one has the name Sheet1."

	self sheet: ('Sheet{1}' format: { (sheets size + 1) }) with: ('<sheetData>{1}</sheetData>' format: { aString })
]

{ #category : 'accessing' }
XLSXBookFixture >> sharedStrings: aString [

	sharedStrings := aString
]

{ #category : 'writing' }
XLSXBookFixture >> sheet: aName attributes: attributes with: aString [
	"The attributes are those of the sheet in the workbook, such as state."

	sheets add: {
			aName.
			attributes.
			aString }
]

{ #category : 'writing' }
XLSXBookFixture >> sheet: aName with: aString [
	"Add a sheet. The string is what its worksheet element holds."

	self sheet: aName attributes: '' with: aString
]

{ #category : 'accessing' }
XLSXBookFixture >> styles: aString [

	styles := aString
]

{ #category : 'accessing' }
XLSXBookFixture >> workbook [

	^ XLSXWorkbook fromBytes: self bytes
]

{ #category : 'private' }
XLSXBookFixture >> workbookRelationships [

	| targets |
	targets := (1 to: sheets size)
		           collect: [ :each | 'worksheet' -> ('worksheets/sheet{1}.xml' format: { each }) ]
		           as: OrderedCollection.
	targets
		add: 'sharedStrings' -> 'sharedStrings.xml';
		add: 'styles' -> 'styles.xml'.
	^ targets
]

{ #category : 'private' }
XLSXBookFixture >> workbookXML [

	^ self element: 'workbook' with: (String streamContents: [ :stream |
				   stream
					   << prologue;
					   << '<sheets>'.
				   sheets doWithIndex: [ :each :index |
						   stream << ('<sheet name="{1}" sheetId="{2}" r:id="rId{2}" {3}/>' format: {
								    (XLSXXMLWriter escapedAttribute: each first).
								    index.
								    each second }) ].
				   stream
					   << '</sheets>';
					   << epilogue ])
]
