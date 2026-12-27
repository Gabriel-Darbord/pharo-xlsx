Class {
	#name : 'XLSXNumberedValuesTest',
	#superclass : 'XLSXTestCase',
	#category : 'XLSX-Tests-Editing',
	#package : 'XLSX-Tests',
	#tag : 'Editing'
}

{ #category : 'tests' }
XLSXNumberedValuesTest >> testFindsTheNumbersInARange [
	"With few numbers and with many, and after some have gone."

	| random |
	random := Random seed: 3.
	#( 5 32 33 500 ) do: [ :size |
			| values numbers |
			values := XLSXNumberedValues new.
			numbers := Set new.
			size timesRepeat: [
					| number |
					number := random nextInteger: 1048576.
					numbers add: number.
					values at: number ifAbsentPut: [ number ] ].
			self assert: values size equals: numbers size.
			20 timesRepeat: [
					| first last found |
					first := random nextInteger: 1048576.
					last := random nextInteger: 1048576.
					found := values keysFrom: first to: last.
					self assertCollection: found hasSameElements: (numbers select: [ :each | each between: first and: last ]).
					(found first: (found size min: 5)) do: [ :each |
							self assert: (values removeKey: each) equals: each.
							numbers remove: each ] ] ]
]

{ #category : 'tests' }
XLSXNumberedValuesTest >> testIsEmptyWhenAllHaveGone [

	| values |
	values := XLSXNumberedValues new.
	1 to: 100 do: [ :each | values at: each ifAbsentPut: [ each ] ].
	(values keysFrom: 1 to: 1048576) do: [ :each | values removeKey: each ].
	self assert: values isEmpty.
	self assertEmpty: (values keysFrom: 1 to: 1048576)
]
