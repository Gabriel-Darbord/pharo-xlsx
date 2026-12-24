"
I am the strings that the cells of a workbook share. A cell gives the place of its string, from 0.

	workbook sharedStrings at: 0
"
Class {
	#name : 'XLSXSharedStrings',
	#superclass : 'Object',
	#instVars : [
		'part',
		'strings'
	],
	#category : 'XLSX-Model',
	#package : 'XLSX',
	#tag : 'Model'
}

{ #category : 'instance creation' }
XLSXSharedStrings class >> on: aPart [
	"The part may be nil: a workbook without strings has none."

	^ self new setPart: aPart
]

{ #category : 'accessing' }
XLSXSharedStrings >> at: anIndex [
	"The string at this place, from 0. A place that has none is an error of the file."

	^ self strings at: anIndex + 1 ifAbsent: [
			  XLSXFormatError signal: ('A cell uses the shared string {1}, but the workbook has {2}.' format: {
						   anIndex.
						   self strings size }) ]
]

{ #category : 'accessing' }
XLSXSharedStrings >> part [
	^ part
]

{ #category : 'private' }
XLSXSharedStrings >> readFrom: aScanner [

	| read |
	read := OrderedCollection new.
	[ aScanner next isNil ] whileFalse: [
		(aScanner kind = #start and: [ aScanner name = #si ]) ifTrue: [ read add: (XLSXEscapes decode: aScanner nextRichText) ] ].
	^ read asArray
]

{ #category : 'initialization' }
XLSXSharedStrings >> setPart: aPart [

	part := aPart
]

{ #category : 'accessing' }
XLSXSharedStrings >> size [

	^ self strings size
]

{ #category : 'accessing' }
XLSXSharedStrings >> strings [

	^ strings ifNil: [ strings := part ifNil: [ #(  ) ] ifNotNil: [ self readFrom: part scanner ] ]
]
