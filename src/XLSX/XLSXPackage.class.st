"
I am the package of a workbook: its parts, their content types and the relationships between them, as the Open Packaging Conventions define them. A part that nobody changes keeps its compressed bytes.

	package := XLSXPackage fromBytes: bytes.
	part := package partNamed: 'xl/workbook.xml'.
	part contentType.
	part relationships ofType: 'worksheet'.
	package writeOn: binaryStream
"
Class {
	#name : 'XLSXPackage',
	#superclass : 'Object',
	#instVars : [
		'archive',
		'limits',
		'parts',
		'partsByName',
		'contentTypes'
	],
	#category : 'XLSX-Package',
	#package : 'XLSX',
	#tag : 'Package'
}

{ #category : 'instance creation' }
XLSXPackage class >> fromBytes: aByteArray [

	^ self fromBytes: aByteArray limits: XLSXLimits new
]

{ #category : 'instance creation' }
XLSXPackage class >> fromBytes: aByteArray limits: aLimits [

	^ self new setArchive: (XLSXArchive fromBytes: aByteArray limits: aLimits) limits: aLimits
]

{ #category : 'instance creation' }
XLSXPackage class >> newWorkbook [
	"The parts of a workbook without sheets."

	^ self fromBytes: (ByteArray streamContents: [ :stream |
				   | writer |
				   writer := XLSXArchiveWriter on: stream.
				   self newWorkbookParts do: [ :each |
					   writer
						   addMemberNamed: each key
						   contents: ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' , each value) utf8Encoded ].
				   writer finish ])
]

{ #category : 'private' }
XLSXPackage class >> newWorkbookParts [
	"XLSXStyles adds the styles, and a workbook adds its sheets."

	^ {
		  ('[Content_Types].xml'
		   ->
		   '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/></Types>').
		  ('_rels/.rels'
		   ->
		   '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>').
		  ('xl/workbook.xml'
		   ->
		   '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><bookViews><workbookView/></bookViews><sheets/></workbook>') }
]

{ #category : 'editing' }
XLSXPackage >> addPart: aPart [

	parts add: aPart.
	^ partsByName at: aPart name asLowercase put: aPart
]

{ #category : 'editing' }
XLSXPackage >> addPartNamed: aString contentType: aType contents: aByteArray [

	| part |
	part := self addPartNamed: aString contents: aByteArray.
	contentTypes setTypeOf: aString to: aType.
	^ part
]

{ #category : 'editing' }
XLSXPackage >> addPartNamed: aString contents: aByteArray [

	^ self addPart: (XLSXPart new
			   setPackage: self name: aString member: nil;
			   contents: aByteArray)
]

{ #category : 'checking' }
XLSXPackage >> checkFormat [

	(self partNamed: XLSXContentTypes partName) ifNotNil: [ ^ self ].
	(self partNamed: 'mimetype') ifNotNil: [
		XLSXUnsupportedFormatError signal: 'The file is an OpenDocument file, such as an .ods spreadsheet, not an .xlsx workbook.' ].
	XLSXFormatError signal: 'The file is a ZIP archive but not a workbook: it has no content types.'
]

{ #category : 'accessing' }
XLSXPackage >> contentTypes [
	^ contentTypes
]

{ #category : 'private' }
XLSXPackage >> forgetPart: aPart [

	parts remove: aPart.
	partsByName removeKey: aPart name asLowercase
]

{ #category : 'initialization' }
XLSXPackage >> initialize [

	super initialize.
	limits := XLSXLimits new.
	parts := OrderedCollection new.
	partsByName := Dictionary new.
	contentTypes := XLSXContentTypes on: self
]

{ #category : 'accessing' }
XLSXPackage >> limits [
	^ limits
]

{ #category : 'accessing' }
XLSXPackage >> partNamed: aString [
	"The part, or nil. Upper and lower case are the same in the names of parts."

	^ partsByName at: aString asLowercase ifAbsent: [ nil ]
]

{ #category : 'accessing' }
XLSXPackage >> parts [
	^ parts
]

{ #category : 'accessing' }
XLSXPackage >> partsReachableFrom: aPart [
	"The part with those that its relationships lead to, directly or not."

	^ self partsReachableFrom: aPart without: nil
]

{ #category : 'accessing' }
XLSXPackage >> partsReachableFrom: aPart without: anotherPart [
	"The parts that the relationships lead to when they may not go through the other part."

	| found pending |
	found := OrderedCollection new.
	pending := OrderedCollection with: aPart.
	[ pending isEmpty ] whileFalse: [
			| next |
			next := pending removeFirst.
			(next == anotherPart or: [ found includes: next ]) ifFalse: [
					found add: next.
					next relationships do: [ :each | each part ifNotNil: [ :part | pending add: part ] ] ] ].
	^ found
]

{ #category : 'accessing' }
XLSXPackage >> partsWithType: aString [
	"The parts with a content type that includes the string."

	^ parts select: [ :each | (each contentType ifNil: [ '' ]) includesSubstring: aString ]
]

{ #category : 'accessing' }
XLSXPackage >> relationships [
	"Those that leave from the package itself."

	^ XLSXRelationships from: (XLSXPart new setPackage: self name: '' member: nil)
]

{ #category : 'editing' }
XLSXPackage >> removePart: aPart [
	"Remove the part with its content type and with the relationships that leave from it, but not those that lead to it."

	aPart name isEmpty ifTrue: [ ^ self ].
	contentTypes removeTypeOf: aPart name.
	(self partNamed: (XLSXRelationships partNameFor: aPart name)) ifNotNil: [ :relations | self forgetPart: relations ].
	self forgetPart: aPart
]

{ #category : 'initialization' }
XLSXPackage >> setArchive: anArchive limits: aLimits [

	archive := anArchive.
	limits := aLimits.
	archive members do: [ :each | self addPart: (XLSXPart new setPackage: self name: each name member: each) ].
	self checkFormat
]

{ #category : 'accessing' }
XLSXPackage >> unusedNameLike: aPattern [
	"A name that no part has. The pattern is such as ''xl/worksheets/sheet{1}.xml''."

	| number |
	number := 1.
	[ (self partNamed: (aPattern format: { number })) isNil ] whileFalse: [ number := number + 1 ].
	^ aPattern format: { number }
]

{ #category : 'writing' }
XLSXPackage >> writeOn: aBinaryStream [
	"The parts that a block writes come first, since writing them may change the others, such as the styles."

	| writer |
	writer := XLSXArchiveWriter on: aBinaryStream.
	parts select: [ :each | each isWrittenByBlock ] thenDo: [ :each | each writeOn: writer ].
	parts reject: [ :each | each isWrittenByBlock ] thenDo: [ :each | each writeOn: writer ].
	writer finish
]
