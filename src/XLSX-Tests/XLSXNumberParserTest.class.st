"
I test that a number read is the closest float, with the digits that the file has.
"
Class {
	#name : 'XLSXNumberParserTest',
	#superclass : 'TestCase',
	#category : 'XLSX-Tests-Reading',
	#package : 'XLSX-Tests',
	#tag : 'Reading'
}

{ #category : 'tests' }
XLSXNumberParserTest >> testReadsAHostileNumberFast [

	self
		should: [
				self assert: (XLSXNumberParser numberFrom: '1E-99999') equals: 0.0.
				self assert: (XLSXNumberParser numberFrom: (String new: 1000000 withAll: $9)) isNil ]
		notTakeMoreThan: 1 second
]

{ #category : 'tests' }
XLSXNumberParserTest >> testReadsIntegersAndFloats [

	self assert: (XLSXNumberParser numberFrom: '42') isInteger.
	self assert: (XLSXNumberParser numberFrom: '42.0') isFloat.
	self assert: (XLSXNumberParser numberFrom: '1E3') equals: 1000.0.
	self assert: (XLSXNumberParser numberFrom: ' -1.5 ') equals: -1.5.
	self assert: (XLSXNumberParser numberFrom: '.5') equals: 0.5.
	self assert: (XLSXNumberParser numberFrom: '12345678901234567890') equals: 12345678901234567890
]

{ #category : 'tests' }
XLSXNumberParserTest >> testReadsTheClosestFloat [
	"Some of these need more than the precision of a float to be read right."

	| random |
	self assert: (XLSXNumberParser numberFrom: '0.1') equals: 0.1.
	self assert: (XLSXNumberParser numberFrom: '5E-324') equals: Float fminDenormalized.
	self assert: (XLSXNumberParser numberFrom: '1.7976931348623157E308') equals: Float fmax.
	random := Random seed: 89.
	1000 timesRepeat: [
			| float |
			float := random next - 0.5 * (10.0 raisedTo: (random nextInteger: 40) - 20).
			self assert: (XLSXNumberParser numberFrom: float printString) equals: float ]
]

{ #category : 'tests' }
XLSXNumberParserTest >> testRefusesWhatIsNoNumber [

	#( '' ' ' 'a' '1a' '1,5' '1.2.3' '1E' '1E+' '-' '.' 'NaN' 'Infinity' '1E999' '0x10' ) do: [ :each |
		self assert: (XLSXNumberParser numberFrom: each) isNil ]
]
