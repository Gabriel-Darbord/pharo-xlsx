"
I do the part of the checks that needs Pharo: I read, change and write workbooks into a folder. The script scripts/check.sh evaluates me, then runs the scripts of the folder checks, which compare my work with other programs.

	XLSXCheckRun on: 'spreadsheet' asFileReference in: '/tmp/checks' asFileReference
"
Class {
	#name : 'XLSXCheckRun',
	#superclass : 'Object',
	#category : 'XLSX-Checks-Checks',
	#package : 'XLSX-Checks',
	#tag : 'Checks'
}

{ #category : 'private' }
XLSXCheckRun class >> checkGrowthOf: aMeasure named: aString [

	self log: aString , ': {1}' with: aMeasure printString.
	aMeasure growth > 200000000 ifTrue: [ self error: aString , ' needs too much memory' ]
]

{ #category : 'checking' }
XLSXCheckRun class >> editsIn: aFolder [
	"Make the edits that checks/random_edits.py wrote, and those of the large sheets of checks/make_scale.py."

	self step: 'make random edits' do: [ XLSXSequenceCheck editFolder: aFolder / 'sequences' to: aFolder / 'sequences-edited' ].
	self step: 'make single edits' do: [ XLSXSequenceCheck editFolder: aFolder / 'simple' to: aFolder / 'simple-edited' ].
	self step: 'edit large sheets' do: [ XLSXScaleCheck on: aFolder / 'scale' ]
]

{ #category : 'checking' }
XLSXCheckRun class >> largeIn: aFolder [
	"Write and read a sheet of 500,000 rows. The image must not grow by 200 MB."

	| file |
	file := aFolder ensureCreateDirectory / 'large.xlsx'.
	self checkGrowthOf: (XLSXMeasure writeRows: 500000 to: file) named: 'write a large sheet'.
	self checkGrowthOf: (XLSXMeasure readRowsOf: file) named: 'read a large sheet'
]

{ #category : 'private' }
XLSXCheckRun class >> log: aPattern with: anObject [

	Transcript
		show: (aPattern format: { anObject });
		cr;
		flush
]

{ #category : 'checking' }
XLSXCheckRun class >> on: originals in: aFolder [
	"The originals are workbooks of any kind. The folder gets dumps, edited copies and random workbooks."

	self step: 'read' do: [ XLSXDump dumpFolder: originals to: aFolder / 'dumps' / 'pharo' ].
	self step: 'edit cells' do: [ XLSXEditCheck editFolder: originals to: aFolder / 'edited' ].
	self step: 'move rows, columns and sheets' do: [ XLSXOperationCheck on: originals to: aFolder / 'operations' ].
	self step: 'write 200 random workbooks' do: [ XLSXRandomWorkbook write: 200 to: aFolder / 'random' seed: 1 ]
]

{ #category : 'private' }
XLSXCheckRun class >> step: aString do: aBlock [

	self log: aString , ': {1} s' with: aBlock timeToRun asSeconds
]
