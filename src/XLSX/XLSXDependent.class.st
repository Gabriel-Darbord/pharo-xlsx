"
I am the place of a formula that depends on other cells. My result covers one cell, or an area when the formula is an array formula.
"
Class {
	#name : 'XLSXDependent',
	#superclass : 'Object',
	#instVars : [
		'sheet',
		'reference',
		'resultArea',
		'isStale'
	],
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'instance creation' }
XLSXDependent class >> sheet: aSheet reference: aReference resultArea: anArea [

	^ self new setSheet: aSheet reference: aReference resultArea: anArea
]

{ #category : 'editing' }
XLSXDependent >> beStale [

	isStale := true
]

{ #category : 'testing' }
XLSXDependent >> isStale [

	^ isStale
]

{ #category : 'printing' }
XLSXDependent >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: reference;
		nextPut: $)
]

{ #category : 'accessing' }
XLSXDependent >> reference [

	^ reference
]

{ #category : 'accessing' }
XLSXDependent >> resultArea [

	^ resultArea
]

{ #category : 'initialization' }
XLSXDependent >> setSheet: aSheet reference: aReference resultArea: anArea [

	sheet := aSheet.
	reference := aReference.
	resultArea := anArea.
	isStale := false
]

{ #category : 'accessing' }
XLSXDependent >> sheet [

	^ sheet
]
