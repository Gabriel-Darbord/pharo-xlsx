"
I plan a change of a whole sheet that keeps its cells where they are. The part of the sheet, its relationships and its number in the workbook stay the same.
"
Class {
	#name : 'XLSXSheetChangePlan',
	#superclass : 'XLSXShiftPlan',
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'private' }
XLSXSheetChangePlan >> namesOfPartsToChange [

	^ #(  )
]

{ #category : 'running' }
XLSXSheetChangePlan >> performShift [
	"The formulas are in the same cells, so the order in which Excel computed them is still right."

	workbook forgetDependencies
]

{ #category : 'planning' }
XLSXSheetChangePlan >> plan [

	self
		forgetEdits;
		checkParts;
		planSheets;
		planNames;
		planAllParts;
		planWorkbook
]

{ #category : 'planning' }
XLSXSheetChangePlan >> planWorkbook [
	"What the workbook itself says of its sheets."

	self subclassResponsibility
]

{ #category : 'accessing' }
XLSXSheetChangePlan >> sheetElement [

	^ (workbook document root elementsAt: #sheets named: #sheet) at: (workbook allSheets indexOf: shift sheet)
]

{ #category : 'accessing' }
XLSXSheetChangePlan >> unknownTypes [
	"The other parts count the sheets by their numbers, which stay."

	^ super unknownTypes reject: [ :each | each key = 'volatileDependencies' ]
]
