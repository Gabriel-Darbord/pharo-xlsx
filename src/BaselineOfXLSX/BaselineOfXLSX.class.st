"
I load XLSX, which reads, edits and writes Excel workbooks.

	Metacello new
		baseline: 'XLSX';
		repository: 'github://Gabriel-Darbord/pharo-xlsx:main/src';
		load

The group Core has no tables for the inspector, which the default group adds. The group Computation adds the computation of formulas, with another project, SpreadsheetFormulas, that no other group for users loads. None of them has the tests: load the group Tests, Computation-Tests or all to have them.
"
Class {
	#name : 'BaselineOfXLSX',
	#superclass : 'BaselineOf',
	#category : 'BaselineOfXLSX',
	#package : 'BaselineOfXLSX'
}

{ #category : 'baselines' }
BaselineOfXLSX >> baseline: spec [

	<baseline>
	spec for: #common do: [
			spec
				baseline: 'SpreadsheetFormulas'
				with: [ spec repository: 'github://Gabriel-Darbord/pharo-spreadsheet-formulas:b53ccdaeaadc9105081300e89e40e2e1e2292bff/src' ].
			spec
				package: 'XLSX';
				package: 'XLSX-UI' with: [ spec requires: #( 'XLSX' ) ];
				package: 'XLSX-Tests' with: [ spec requires: #( 'XLSX' 'XLSX-UI' ) ];
				package: 'XLSX-Checks' with: [ spec requires: #( 'XLSX' ) ];
				package: 'XLSX-Computation' with: [ spec requires: #( 'XLSX' 'SpreadsheetFormulas' ) ];
				package: 'XLSX-Computation-Tests' with: [ spec requires: #( 'XLSX-Computation' 'XLSX-Tests' ) ];
				package: 'XLSX-Computation-Checks' with: [ spec requires: #( 'XLSX-Computation' 'XLSX-Checks' ) ].
			spec
				group: 'default' with: #( 'Core' 'XLSX-UI' );
				group: 'Core' with: #( 'XLSX' );
				group: 'Computation' with: #( 'Core' 'XLSX-Computation' );
				group: 'Tests' with: #( 'default' 'XLSX-Tests' );
				group: 'Computation-Tests' with: #( 'Tests' 'Computation' 'XLSX-Computation-Tests' );
				group: 'Checks' with: #( 'default' 'XLSX-Checks' );
				group: 'Computation-Checks' with: #( 'Checks' 'Computation' 'XLSX-Computation-Checks' );
				group: 'all' with: #( 'Computation-Tests' 'Computation-Checks' ) ]
]
