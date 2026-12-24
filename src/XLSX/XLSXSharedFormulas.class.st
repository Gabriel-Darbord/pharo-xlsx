"
I hold the formulas of a sheet that several cells share. The file gives each of them a number, but two of them may have the same one. So I choose by the place of the cell too.

	sheet sharedFormulas formulaWithIndex: 0 for: (XLSXReference from: 'A2')
"
Class {
	#name : 'XLSXSharedFormulas',
	#superclass : 'Object',
	#instVars : [
		'formulas'
	],
	#category : 'XLSX-Formulas',
	#package : 'XLSX',
	#tag : 'Formulas'
}

{ #category : 'adding' }
XLSXSharedFormulas >> add: aFormula [

	(formulas at: aFormula sharedIndex ifAbsentPut: [ OrderedCollection new ]) add: aFormula.
	^ aFormula
]

{ #category : 'accessing' }
XLSXSharedFormulas >> formulaWithIndex: anInteger at: aReference [
	"The formula that this cell gives to the others, or nil."

	^ (formulas at: anInteger ifAbsent: [ ^ nil ]) detect: [ :each | each masterCell = aReference ] ifNone: [ nil ]
]

{ #category : 'accessing' }
XLSXSharedFormulas >> formulaWithIndex: anInteger for: aReference [
	"The formula that the cell shares, or nil. When several have the number, it is the last one before the cell, and first of all one whose area has the cell."

	| found before |
	found := formulas at: anInteger ifAbsent: [ ^ nil ].
	found size < 2 ifTrue: [ ^ found ifEmpty: [ nil ] ifNotEmpty: [ found first ] ].
	before := (found select: [ :each | each masterCell isBefore: aReference ]) sort: [ :a :b | b masterCell isBefore: a masterCell ].
	before ifEmpty: [ ^ found first ].
	^ before
		  detect: [ :each | each area isNotNil and: [ each area includesRow: aReference row column: aReference column ] ]
		  ifNone: [ before first ]
]

{ #category : 'initialization' }
XLSXSharedFormulas >> initialize [

	super initialize.
	formulas := Dictionary new
]

{ #category : 'removing' }
XLSXSharedFormulas >> remove: aFormula [

	formulas at: aFormula sharedIndex ifPresent: [ :found | found remove: aFormula ifAbsent: [ ] ]
]

{ #category : 'adding' }
XLSXSharedFormulas >> replace: aFormula with: anotherFormula [

	self
		remove: aFormula;
		add: anotherFormula
]
