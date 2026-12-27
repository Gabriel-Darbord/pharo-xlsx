"
I give a sheet another name, and change the name in all the formulas, charts, links and pivot tables that use it.
	(workbook planToRenameSheet: sheet to: 'June') run
"
Class {
	#name : 'XLSXSheetRenamingPlan',
	#superclass : 'XLSXSheetChangePlan',
	#category : 'XLSX-Editing',
	#package : 'XLSX',
	#tag : 'Editing'
}

{ #category : 'running' }
XLSXSheetRenamingPlan >> performShift [

	super performShift.
	shift sheet name: shift newName
]

{ #category : 'planning' }
XLSXSheetRenamingPlan >> planWorkbook [

	self
		set: #name
		of: self sheetElement
		to: shift newName
		in: workbook document
]
