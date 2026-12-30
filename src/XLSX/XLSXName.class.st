"
I am a name that the workbook gives to an area, a formula or a value.

	name := workbook nameAt: 'Total'.
	name formula.	""'Sheet1!$B$2:$B$9'""
	name sheet	""the only sheet that may use the name, or nil""
"
Class {
	#name : 'XLSXName',
	#superclass : 'Object',
	#instVars : [
		'workbook',
		'name',
		'formula',
		'sheetIndex',
		'isHidden',
		'isMacro'
	],
	#category : 'XLSX-Model',
	#package : 'XLSX',
	#tag : 'Model'
}

{ #category : 'accessing' }
XLSXName >> area [
	"The area that I stand for, or nil when I am a formula, a value or an error."

	^ (XLSXFormulaReference from: formula ifInvalid: [ nil ]) ifNotNil: [ :reference | reference area ]
]

{ #category : 'accessing' }
XLSXName >> formula [
	^ formula
]

{ #category : 'accessing' }
XLSXName >> isHidden [
	^ isHidden
]

{ #category : 'testing' }
XLSXName >> isMacro [
	"Whether I am a function or a macro that somebody wrote, and no area, formula or value."

	^ isMacro
]

{ #category : 'accessing' }
XLSXName >> name [
	^ name
]

{ #category : 'printing' }
XLSXName >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: name;
		nextPut: $)
]

{ #category : 'initialization' }
XLSXName >> setWorkbook: aWorkbook element: anElement [

	workbook := aWorkbook.
	name := anElement attributeAt: #name ifAbsent: [ '' ].
	formula := anElement text.
	sheetIndex := anElement integerAt: #localSheetId.
	isHidden := anElement booleanAt: #hidden.
	isMacro := #( #function #vbProcedure #xlm ) anySatisfy: [ :each | anElement booleanAt: each ]
]

{ #category : 'accessing' }
XLSXName >> sheet [
	"The only sheet that may use me, or nil when all of them may."

	^ sheetIndex ifNotNil: [ workbook allSheets at: sheetIndex + 1 ifAbsent: [ nil ] ]
]

{ #category : 'accessing' }
XLSXName >> workbook [
	^ workbook
]
