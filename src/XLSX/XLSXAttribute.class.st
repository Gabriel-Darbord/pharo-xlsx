"
I am an attribute of an XLSXElement, with my place in the document.

	attribute localName.	""#sheetId""
	attribute value.	""'1'""
"
Class {
	#name : 'XLSXAttribute',
	#superclass : 'Object',
	#instVars : [
		'name',
		'value',
		'start',
		'stop',
		'valueStart',
		'valueStop'
	],
	#category : 'XLSX-XML',
	#package : 'XLSX',
	#tag : 'XML'
}

{ #category : 'testing' }
XLSXAttribute >> declaresNamespace [

	^ name declaresNamespace
]

{ #category : 'accessing' }
XLSXAttribute >> localName [

	^ name localName
]

{ #category : 'accessing' }
XLSXAttribute >> prefix [

	^ name prefix
]

{ #category : 'accessing' }
XLSXAttribute >> qualifiedName [

	^ name qualifiedName
]

{ #category : 'initialization' }
XLSXAttribute >> setName: aName value: aString from: startOffset to: stopOffset [
	"The attribute starts with its name, and ends with a quote after the value."

	name := aName.
	value := aString.
	valueStart := startOffset.
	valueStop := stopOffset
]

{ #category : 'accessing' }
XLSXAttribute >> start [
	^ start
]

{ #category : 'accessing' }
XLSXAttribute >> stop [
	^ stop
]

{ #category : 'accessing' }
XLSXAttribute >> value [
	^ value
]

{ #category : 'accessing' }
XLSXAttribute >> valueStart [
	^ valueStart
]

{ #category : 'accessing' }
XLSXAttribute >> valueStop [
	^ valueStop
]
