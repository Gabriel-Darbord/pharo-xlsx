"
I test which number formats are those of a date, a time or a duration.
"
Class {
	#name : 'XLSXNumberFormatTest',
	#superclass : 'TestCase',
	#category : 'XLSX-Tests-Reading',
	#package : 'XLSX-Tests',
	#tag : 'Reading'
}

{ #category : 'tests' }
XLSXNumberFormatTest >> testFindsDates [

	#( 'yyyy-mm-dd' 'd/m/yy' 'h:mm' 'mmm' '[$-409]d mmm yyyy;@' 'ss.00' '[Red]yyyy' 'AM/PM h' ) do: [ :each |
		self assert: (XLSXNumberFormat code: each) isDate ]
]

{ #category : 'tests' }
XLSXNumberFormatTest >> testFindsDurations [

	#( '[h]:mm' '[hh]:mm:ss' '[mm]:ss' '[ss]' ) do: [ :each | self assert: (XLSXNumberFormat code: each) isDuration ].
	#( 'h:mm' '[Red]0' '[$-409]h' ) do: [ :each | self deny: (XLSXNumberFormat code: each) isDuration ]
]

{ #category : 'tests' }
XLSXNumberFormatTest >> testFindsNumbers [

	#( 'General' '0.00' '#,##0 "days"' '0\d' '[Red]0' '[$EUR-409]0' '0.00E+00' '@' '' '_d0' '*y0' '0;[Red]yyyy' ) do: [ :each |
		self deny: (XLSXNumberFormat code: each) isDate ]
]
