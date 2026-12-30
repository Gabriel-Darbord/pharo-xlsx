"
I do the part of the checks of the group Computation that needs Pharo. The script scripts/check.sh evaluates me, then compares my work with the results that Excel stored, and with other programs.

	XLSXComputationCheckRun on: 'spreadsheet' asFileReference in: '/tmp/checks' asFileReference
"
Class {
	#name : 'XLSXComputationCheckRun',
	#superclass : 'Object',
	#category : 'XLSX-Computation-Checks',
	#package : 'XLSX-Computation-Checks'
}

{ #category : 'checking' }
XLSXComputationCheckRun class >> on: originals in: aFolder [

	XLSXCheckRun step: 'compute the formulas' do: [ XLSXResultCheck on: originals to: aFolder / 'results.tsv' ].
	XLSXCheckRun step: 'change inputs and compute' do: [ XLSXInputCheck on: originals to: aFolder / 'inputs' ].
	XLSXCheckRun step: 'read the new results' do: [ XLSXDump dumpFolder: aFolder / 'inputs' to: aFolder / 'inputs-dumps' / 'pharo' ]
]
