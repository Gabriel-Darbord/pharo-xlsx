"
I am an Excel workbook. I read it, edit it without losing what the edit does not touch, and write it.

	workbook := XLSXWorkbook fromFile: 'report.xlsx' asFileReference.
	(workbook sheetNamed: 'Sales') at: 'B2'.
	workbook sheets first rowsDo: [ :row | Transcript show: row values printString; cr ]

A sheet is read when it is asked for. An error in a sheet does not stop the reading of the others.
"
Class {
	#name : 'XLSXWorkbook',
	#superclass : 'Object',
	#instVars : [
		'package',
		'part',
		'sheets',
		'sharedStrings',
		'styles',
		'calendar'
	],
	#category : 'XLSX-Model',
	#package : 'XLSX',
	#tag : 'Model'
}

{ #category : 'instance creation' }
XLSXWorkbook class >> fromBytes: aByteArray [

	^ self fromBytes: aByteArray limits: XLSXLimits new
]

{ #category : 'instance creation' }
XLSXWorkbook class >> fromBytes: aByteArray limits: aLimits [
	"The limits protect the image from a file made to fill its memory."

	^ self basicNew setPackage: (XLSXPackage fromBytes: aByteArray limits: aLimits)
]

{ #category : 'instance creation' }
XLSXWorkbook class >> fromFile: aFileReference [

	^ self fromFile: aFileReference limits: XLSXLimits new
]

{ #category : 'instance creation' }
XLSXWorkbook class >> fromFile: aFileReference limits: aLimits [

	^ self fromBytes: (aFileReference asFileReference binaryReadStreamDo: [ :stream | stream upToEnd ]) limits: aLimits
]

{ #category : 'accessing' }
XLSXWorkbook >> allSheets [
	"The sheets in the order of their tabs, with those that hold a chart or a dialog and no cells."

	^ sheets
]

{ #category : 'accessing' }
XLSXWorkbook >> calendar [

	^ calendar ifNil: [
			  calendar := XLSXCalendar new.
			  (self document root elementNamed: #workbookPr) ifNotNil: [ :element | calendar startsIn1904: (element booleanAt: #date1904) ].
			  calendar ]
]

{ #category : 'checking' }
XLSXWorkbook >> checkType [

	| type root |
	type := (part contentType ifNil: [ '' ]) asLowercase.
	((type includesSubstring: 'sheet.binary') or: [ part name endsWith: '.bin' ]) ifTrue: [
		XLSXUnsupportedFormatError signal: 'The file is a binary workbook, .xlsb. This library reads .xlsx and .xlsm.' ].
	root := self document root.
	root name = #workbook ifFalse: [
			XLSXUnsupportedFormatError signal:
				('The file is another document of Office than a workbook: its main part is {1}.' format: { part name }) ].
	(#( 'http://schemas.openxmlformats.org/spreadsheetml/2006/main' 'http://purl.oclc.org/ooxml/spreadsheetml/main' ) includes:
		 root namespace) ifFalse: [
			XLSXUnsupportedFormatError signal:
				('The workbook is in a variant of the format that this library does not read: {1}.' format: { root namespace printString }) ]
]

{ #category : 'accessing' }
XLSXWorkbook >> document [
	"The XML of the workbook, which names the sheets."

	^ part document
]

{ #category : 'testing' }
XLSXWorkbook >> hasMacros [

	^ (part relationships partOfType: 'vbaProject') isNotNil
]

{ #category : 'accessing' }
XLSXWorkbook >> nameAt: aString [
	"The name that all sheets may use, or nil."

	^ self names detect: [ :each | (each name sameAs: aString) and: [ each sheet isNil ] ] ifNone: [ nil ]
]

{ #category : 'accessing' }
XLSXWorkbook >> names [
	"The names that the workbook gives to areas and formulas."

	^ (self document root elementsAt: #definedNames named: #definedName) collect: [ :each |
		  XLSXName new setWorkbook: self element: each ]
]

{ #category : 'accessing' }
XLSXWorkbook >> package [
	^ package
]

{ #category : 'accessing' }
XLSXWorkbook >> part [
	^ part
]

{ #category : 'printing' }
XLSXWorkbook >> printOn: aStream [

	super printOn: aStream.
	sheets ifNil: [ ^ self ].
	aStream nextPut: $(.
	sheets do: [ :each | aStream print: each name ] separatedBy: [ aStream space ].
	aStream nextPut: $)
]

{ #category : 'initialization' }
XLSXWorkbook >> readSheets [

	sheets := (self document root elementsAt: #sheets named: #sheet) asOrderedCollection collect: [ :each |
		          XLSXSheet new setWorkbook: self element: each ]
]

{ #category : 'initialization' }
XLSXWorkbook >> setPackage: aPackage [

	package := aPackage.
	part := aPackage relationships partOfType: 'officeDocument'.
	part ifNil: [ XLSXFormatError signal: 'The file does not say which of its parts is the workbook.' ].
	self checkType.
	self readSheets
]

{ #category : 'accessing' }
XLSXWorkbook >> sharedStrings [

	^ sharedStrings ifNil: [ sharedStrings := XLSXSharedStrings on: (part relationships partOfType: 'sharedStrings') ]
]

{ #category : 'accessing' }
XLSXWorkbook >> sheetNamed: aString [

	^ self
		  sheetNamed: aString
		  ifAbsent: [ XLSXValueError signal: ('The workbook has no sheet named {1}.' format: { aString printString }) ]
]

{ #category : 'accessing' }
XLSXWorkbook >> sheetNamed: aString ifAbsent: aBlock [
	"Upper and lower case are the same in the names of sheets."

	^ sheets detect: [ :each | each name sameAs: aString ] ifNone: aBlock
]

{ #category : 'accessing' }
XLSXWorkbook >> sheets [
	"The sheets with cells, in the order of their tabs, hidden ones included."

	^ sheets select: [ :each | each isWorksheet ]
]

{ #category : 'accessing' }
XLSXWorkbook >> styles [

	^ styles ifNil: [ styles := XLSXStyles on: (part relationships partOfType: 'styles') ]
]
