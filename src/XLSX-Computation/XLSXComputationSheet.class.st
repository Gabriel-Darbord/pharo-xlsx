"
I am a sheet of a file for the engine. I stop a formula that reads a cell without a value, and I know the formulas of the cells whose result comes from the file, which SUBTOTAL and FORMULATEXT ask for.
"
Class {
	#name : 'XLSXComputationSheet',
	#superclass : 'SFSheet',
	#instVars : [
		'storedFormulas'
	],
	#category : 'XLSX-Computation-Engine',
	#package : 'XLSX-Computation',
	#tag : 'Engine'
}

{ #category : 'values' }
XLSXComputationSheet >> areaFor: anArea [
	"The area of the engine for one of the file."

	^ SFArea
		  sheet: self
		  top: anArea firstRow
		  left: anArea firstColumn
		  bottom: anArea lastRow
		  right: anArea lastColumn
]

{ #category : 'private - spilling' }
XLSXComputationSheet >> checkSizeOf: aValue in: aFormulaCell [
	"An array formula of Excel 365 fills as many cells as its array has. The file gives the cells that it filled last. I do not move the others away to make space."

	| size |
	size := aFormulaCell formula area ifNil: [ ^ self ].
	(cells hasDynamicArrayAtRow: aFormulaCell row column: aFormulaCell column) ifFalse: [ ^ self ].
	(aValue sfType == #array
		 ifTrue: [ aValue columns @ aValue rows ]
		 ifFalse: [ 1 @ 1 ]) = size ifFalse: [
		XLSXComputationStop because: 'the array has another size now than the cells that it fills in the file' ]
]

{ #category : 'private - spilling' }
XLSXComputationSheet >> does: aFormulaCell fillRow: row column: column [
	"Whether the cell takes its value from this formula. In a wrong file, a cell in the area of an array formula may have a formula of its own, or be in the area of another array."

	(row = aFormulaCell row and: [ column = aFormulaCell column ]) ifTrue: [ ^ true ].
	(cells cellAtRow: row column: column) ifNotNil: [ :cell | cell hasFormula ifTrue: [ ^ false ] ].
	^ (self spillAnchorAtRow: row column: column) ifNil: [ true ] ifNotNil: [ :anchor | anchor == aFormulaCell ]
]

{ #category : 'contents' }
XLSXComputationSheet >> formulaCellAtRow: row column: column [
	"Also the cells whose result comes from the file."

	^ (super formulaCellAtRow: row column: column) ifNil: [
			  storedFormulas
				  at: (self keyOfRow: row column: column)
				  ifAbsentPut: [
				  (cells cellAtRow: row column: column) ifNotNil: [ :cell | cell hasFormula ifTrue: [ self storedFormulaCellFor: cell ] ] ] ]
]

{ #category : 'initialization' }
XLSXComputationSheet >> initialize [

	super initialize.
	storedFormulas := Dictionary new
]

{ #category : 'private' }
XLSXComputationSheet >> storedFormulaCellFor: aCell [

	| formulaCell |
	formulaCell := SFFormulaCell
		               sheet: self
		               row: aCell row number
		               column: aCell column
		               formula: (cells formulaOf: aCell).
	aCell formulaObject isArray ifTrue: [ formulaCell spillArea: (self areaFor: aCell resultArea) ].
	^ formulaCell
]

{ #category : 'values' }
XLSXComputationSheet >> valueAtRow: row column: column [

	| value |
	value := super valueAtRow: row column: column.
	value sfType == #notComputed ifTrue: [ XLSXComputationStop signalValue: (value forSheet: self row: row column: column) ].
	^ value
]
