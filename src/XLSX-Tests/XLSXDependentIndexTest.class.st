"
I test how the formulas that read an area are found.
"
Class {
	#name : 'XLSXDependentIndexTest',
	#superclass : 'XLSXTestCase',
	#category : 'XLSX-Tests-Editing',
	#package : 'XLSX-Tests',
	#tag : 'Editing'
}

{ #category : 'private' }
XLSXDependentIndexTest >> areaFrom: aRandom rows: rows columns: columns [
	"One of three areas is one row high, and one of three is one column wide."

	| row column |
	row := aRandom nextInteger: rows.
	column := aRandom nextInteger: columns.
	^ XLSXArea
		  firstRow: row
		  column: column
		  lastRow: ((aRandom nextInteger: 3) = 1
				   ifTrue: [ row ]
				   ifFalse: [ aRandom nextInteger: rows ])
		  column: ((aRandom nextInteger: 3) = 1
				   ifTrue: [ column ]
				   ifFalse: [ aRandom nextInteger: columns ])
]

{ #category : 'private' }
XLSXDependentIndexTest >> checkAreasWith: aRandom rows: rows columns: columns [
	"Compare the index with a look at all the areas. An area that was found may be found again."

	| index areas gone |
	index := XLSXDependentIndex new.
	areas := OrderedCollection new.
	gone := Set new.
	10 timesRepeat: [
			| change found expected |
			5 timesRepeat: [
					areas add: (self areaFrom: aRandom rows: rows columns: columns).
					index add: areas last value: areas size ].
			change := self areaFrom: aRandom rows: rows columns: columns.
			found := Set new.
			index takeIntersecting: change do: [ :each | found add: each ].
			expected := (1 to: areas size) select: [ :each | (gone includes: each) not and: [ (areas at: each) intersects: change ] ].
			self assert: (found reject: [ :each | gone includes: each ]) sorted asArray equals: expected asArray.
			gone addAll: found ]
]

{ #category : 'tests' }
XLSXDependentIndexTest >> testFindsTheAreasOfRandomSheets [

	| random |
	random := Random seed: 7.
	200 timesRepeat: [
			self checkAreasWith: random rows: 8 columns: 6.
			self checkAreasWith: random rows: 100 columns: 100.
			self checkAreasWith: random rows: XLSXReference maximumRow columns: XLSXReference maximumColumn ]
]

{ #category : 'tests' }
XLSXDependentIndexTest >> testForgetsTheAreasThatWereFound [

	| index found |
	index := XLSXDependentIndex new.
	found := OrderedCollection new.
	index add: (XLSXArea from: 'B2') value: 1.
	index add: (XLSXArea from: 'C:D') value: 2.
	2 timesRepeat: [ index takeIntersecting: (XLSXArea from: 'A2:C2') do: [ :each | found add: each ] ].
	self assertCollection: found hasSameElements: #( 1 2 )
]
