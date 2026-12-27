"
I am a change of a whole sheet, such as another name. Its cells stay where they are, but the formulas that name the sheet may need another text.
"
Class {
	#name : 'XLSXSheetChange',
	#superclass : 'XLSXShift',
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'testing' }
XLSXSheetChange class >> isAbstract [

	^ self == XLSXSheetChange
]

{ #category : 'instance creation' }
XLSXSheetChange class >> of: aSheet [

	^ self
		  sheet: aSheet
		  axis: XLSXAxis rows
		  first: 1
		  count: 0
]

{ #category : 'results' }
XLSXSheetChange >> applyAfter: aWorkbook [
	"All is done before."

	
]

{ #category : 'results' }
XLSXSheetChange >> applyBefore: aWorkbook [
	"No cell is lost, so all formulas keep their cells. The results are looked at after the change."

	self changesNothing ifFalse: [ aWorkbook sheetsMoved ]
]

{ #category : 'testing' }
XLSXSheetChange >> changesNothing [
	"Whether the sheet is already as I would make it."

	^ self subclassResponsibility
]

{ #category : 'testing' }
XLSXSheetChange >> dependsOnItsUser: aReference [

	^ false
]

{ #category : 'testing' }
XLSXSheetChange >> movesCells [

	^ false
]

{ #category : 'places' }
XLSXSheetChange >> placesFrom: aNumber to: anotherNumber [

	^ {
		  aNumber.
		  anotherNumber }
]

{ #category : 'formulas' }
XLSXSheetChange >> reference: aReference in: aSheet [

	^ self word: aReference in: aSheet
]

{ #category : 'testing' }
XLSXSheetChange >> splits: anArea [

	^ false
]
