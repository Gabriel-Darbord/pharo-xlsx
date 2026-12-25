"
I test the escapes of the characters that XML does not allow, such as _x0007_.
"
Class {
	#name : 'XLSXEscapesTest',
	#superclass : 'TestCase',
	#category : 'XLSX-Tests-XML',
	#package : 'XLSX-Tests',
	#tag : 'XML'
}

{ #category : 'tests' }
XLSXEscapesTest >> testDecodes [

	self assert: (XLSXEscapes decode: 'a_x000D_b') equals: ('a{1}b' format: { String cr }).
	self assert: (XLSXEscapes decode: '_x005F_x000D_') equals: '_x000D_'.
	self assert: (XLSXEscapes decode: 'a_xZZZZ_ _x12') equals: 'a_xZZZZ_ _x12'
]

{ #category : 'tests' }
XLSXEscapesTest >> testDecodesWhatItEncodes [

	{
		String cr.
		String lf.
		'_x005F_'.
		'__x0041__'.
		(String with: (Character value: 16rFFFF)).
		(String with: (Character value: 16r1F600)).
		'' } do: [ :each | self assert: (XLSXEscapes decode: (XLSXEscapes encode: each)) equals: each ]
]

{ #category : 'tests' }
XLSXEscapesTest >> testEncodes [

	self assert: (XLSXEscapes encode: 'a' , (String with: (Character value: 7))) equals: 'a_x0007_'.
	self assert: (XLSXEscapes encode: '_x000D_') equals: '_x005F_x000D_'.
	self assert: (XLSXEscapes encode: 'plain_text') equals: 'plain_text'
]
