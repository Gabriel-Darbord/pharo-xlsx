"
I test the addresses of cells and of areas.
"
Class {
	#name : 'XLSXReferenceTest',
	#superclass : 'TestCase',
	#category : 'XLSX-Tests-Reading',
	#package : 'XLSX-Tests',
	#tag : 'Reading'
}

{ #category : 'tests' }
XLSXReferenceTest >> testNamesColumns [

	self
		assert: (#( 1 26 27 702 703 16384 ) collect: [ :each | XLSXReference nameOfColumn: each ])
		equals: #( 'A' 'Z' 'AA' 'ZZ' 'AAA' 'XFD' ).
	(1 to: 16384) do: [ :each | self assert: (XLSXReference columnNamed: (XLSXReference nameOfColumn: each)) equals: each ]
]

{ #category : 'tests' }
XLSXReferenceTest >> testReadsAddresses [

	| reference |
	reference := XLSXReference from: 'AB3'.
	self assert: reference row equals: 3.
	self assert: reference column equals: 28.
	self assert: (XLSXReference from: '$B$2') asString equals: 'B2'.
	self assert: (XLSXReference from: 'xfd1048576') equals: (XLSXReference row: 1048576 column: 16384).
	self assert: (XLSXReference from: 2 @ 3) asString equals: 'B3'
]

{ #category : 'tests' }
XLSXReferenceTest >> testReadsAreas [

	| area |
	area := XLSXArea from: '$B$2:D10'.
	self assert: area asString equals: 'B2:D10'.
	self assert: area numberOfRows equals: 9.
	self assert: area numberOfColumns equals: 3.
	self assert: (area includesRow: 10 column: 4).
	self deny: (area includesRow: 11 column: 4).
	self assert: (XLSXArea from: 'C5') isOneCell.
	self assert: (area intersects: (XLSXArea from: 'D10:E11')).
	self deny: (area intersects: (XLSXArea from: 'E10:E11'))
]

{ #category : 'tests' }
XLSXReferenceTest >> testRefusesWhatIsNoAddress [

	#( '' 'A' '1' 'A0' 'A1048577' 'XFE1' 'A1:B2' 'A 1' '1A' ) do: [ :each |
			self should: [ XLSXReference from: each ] raise: XLSXValueError.
			self assert: (XLSXReference from: each ifInvalid: [ 0 ]) equals: 0 ]
]
