"
I hold the formulas of a sheet that several cells share. The file gives each of them a number, but two of them may have the same one. So I choose by the place of the cell too.

	sheet sharedFormulas formulaWithIndex: 0 for: (XLSXReference from: 'A2')
"
Class {
	#name : 'XLSXSharedFormulas',
	#superclass : 'Object',
	#instVars : [
		'formulas',
		'masters',
		'indexes'
	],
	#category : 'XLSX-Formulas',
	#package : 'XLSX',
	#tag : 'Formulas'
}

{ #category : 'adding' }
XLSXSharedFormulas >> add: aFormula [
	"The formulas with one number are in the order of the file."

	| found |
	found := formulas at: aFormula sharedIndex ifAbsentPut: [ OrderedCollection new ].
	found add: aFormula beforeIndex: (self lastOf: found before: aFormula masterCell) + 1.
	masters at: aFormula masterCell put: aFormula.
	indexes at: aFormula sharedIndex ifPresent: [ :index | self add: aFormula to: index ].
	^ aFormula
]

{ #category : 'private' }
XLSXSharedFormulas >> add: aFormula to: anIndex [

	aFormula area ifNotNil: [ :area | anIndex add: area value: aFormula ]
]

{ #category : 'accessing' }
XLSXSharedFormulas >> formulaWithIndex: anInteger at: aReference [
	"The formula that this cell gives to the others, or nil."

	| formula |
	formula := masters at: aReference ifAbsent: [ ^ nil ].
	^ formula sharedIndex = anInteger ifTrue: [ formula ]
]

{ #category : 'accessing' }
XLSXSharedFormulas >> formulaWithIndex: anInteger for: aReference [
	"The formula that the cell shares, or nil. When several have the number, it is the last one before the cell, and first of all one whose area has the cell."

	| found last |
	found := formulas at: anInteger ifAbsent: [ ^ nil ].
	last := nil.
	found size < 2 ifTrue: [ ^ found ifEmpty: [ nil ] ifNotEmpty: [ found first ] ].
	(self indexOf: anInteger) row: aReference row column: aReference column do: [ :each |
			((each masterCell isBefore: aReference) and: [ last isNil or: [ last masterCell isBefore: each masterCell ] ]) ifTrue: [
				last := each ] ].
	^ last ifNil: [ found at: ((self lastOf: found before: aReference) max: 1) ]
]

{ #category : 'private' }
XLSXSharedFormulas >> indexOf: anInteger [
	"The areas of the formulas with this number."

	^ indexes at: anInteger ifAbsentPut: [
			  | index |
			  index := XLSXAreaIndex new.
			  (formulas at: anInteger) do: [ :each | self add: each to: index ].
			  index ]
]

{ #category : 'initialization' }
XLSXSharedFormulas >> initialize [

	super initialize.
	formulas := Dictionary new.
	masters := Dictionary new.
	indexes := Dictionary new
]

{ #category : 'private' }
XLSXSharedFormulas >> lastOf: someFormulas before: aReference [
	"The place in the list of the last formula before the cell, or 0."

	(someFormulas isEmpty or: [ someFormulas last masterCell isBefore: aReference ]) ifTrue: [ ^ someFormulas size ].
	^ someFormulas
		  findBinaryIndex: [ :each |
				  (each masterCell isBefore: aReference)
					  ifTrue: [ 1 ]
					  ifFalse: [ -1 ] ]
		  do: [ :index | index ]
		  ifNone: [ :index | index ]
]

{ #category : 'removing' }
XLSXSharedFormulas >> remove: aFormula [

	formulas at: aFormula sharedIndex ifPresent: [ :found | found remove: aFormula ifAbsent: [ ] ].
	(masters at: aFormula masterCell ifAbsent: [ nil ]) == aFormula ifTrue: [ masters removeKey: aFormula masterCell ].
	indexes removeKey: aFormula sharedIndex ifAbsent: [ ]
]

{ #category : 'adding' }
XLSXSharedFormulas >> replace: aFormula with: anotherFormula [

	self
		remove: aFormula;
		add: anotherFormula
]
