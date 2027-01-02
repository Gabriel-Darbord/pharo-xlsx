"
I do as Excel does. A date in a text without a year, such as `3-Apr`, is in the year that the host of my workbook gives, so that it agrees with `TODAY`. The library of formulas takes the year of the clock.

	(XLSXComputationConventions workbook: aComputationWorkbook) numberFromText: '3-Apr'
"
Class {
	#name : 'XLSXComputationConventions',
	#superclass : 'SFConventions',
	#instVars : [
		'workbook'
	],
	#category : 'XLSX-Computation-Engine',
	#package : 'XLSX-Computation',
	#tag : 'Engine'
}

{ #category : 'instance creation' }
XLSXComputationConventions class >> workbook: aComputationWorkbook [

	^ self new setWorkbook: aComputationWorkbook
]

{ #category : 'converting' }
XLSXComputationConventions >> numberReader [

	^ SFTextNumberReader calendar: calendar year: workbook host now year
]

{ #category : 'initialization' }
XLSXComputationConventions >> setWorkbook: aComputationWorkbook [

	workbook := aComputationWorkbook
]
