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

{ #category : 'computing' }
XLSXComputationCheckRun class >> compute: aWorkbook [
	"Like XLSXWorkbook>>compute, at the time of the checks."

	^ self run: (XLSXComputation of: aWorkbook)
]

{ #category : 'computing' }
XLSXComputationCheckRun class >> computeAll: aWorkbook [
	"Like XLSXWorkbook>>computeAll, at the time of the checks."

	^ self run: (XLSXComputation ofAll: aWorkbook)
]

{ #category : 'checking' }
XLSXComputationCheckRun class >> on: originals in: aFolder [

	XLSXCheckRun step: 'compute the formulas' do: [ XLSXResultCheck on: originals to: aFolder / 'results.tsv' ].
	XLSXCheckRun step: 'change inputs and compute' do: [ XLSXInputCheck on: originals to: aFolder / 'inputs' ].
	XLSXCheckRun step: 'read the new results' do: [ XLSXDump dumpFolder: aFolder / 'inputs' to: aFolder / 'inputs-dumps' / 'pharo' ]
]

{ #category : 'private' }
XLSXComputationCheckRun class >> run: aComputation [
	"Each computation gets the same time and the same random numbers, so that two of them can be compared. LIBRE_OFFICE-128382-0.xlsx was computed at this time. The container of LibreOffice, checks/libreoffice/Dockerfile, has it too."

	^ aComputation
		  host: (SFFixedHost now: (DateAndTime fromString: '2019-10-25T10:43:55+00:00') seed: 1);
		  run;
		  yourself
]
