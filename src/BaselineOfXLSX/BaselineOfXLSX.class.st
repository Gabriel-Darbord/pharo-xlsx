"
I load XLSX, which reads, edits and writes Excel workbooks.

	Metacello new
		baseline: 'XLSX';
		repository: 'github://Gabriel-Darbord/pharo-xlsx:main/src';
		load

The default group has no tests. Load the group Tests, or all, to have them.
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
				package: 'XLSX';
				package: 'XLSX-Tests' with: [ spec requires: #( 'XLSX' ) ];
				package: 'XLSX-Checks' with: [ spec requires: #( 'XLSX' ) ].
			spec
				group: 'default' with: #( 'XLSX' );
				group: 'Core' with: #( 'XLSX' );
				group: 'Tests' with: #( 'default' 'XLSX-Tests' );
				group: 'Checks' with: #( 'default' 'XLSX-Checks' );
				group: 'all' with: #( 'Tests' 'Checks' ) ]
]
