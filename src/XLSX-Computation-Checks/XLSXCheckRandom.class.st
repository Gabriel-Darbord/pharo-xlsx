"
I give the same numbers in every version of Pharo, so that a list of known differences stays true. `Random` promises this for one version only. I am the generator of Park and Miller, ""Random number generators: good ones are hard to find"", 1988.

	(XLSXCheckRandom new) nextInteger: 6
"
Class {
	#name : 'XLSXCheckRandom',
	#superclass : 'Object',
	#instVars : [
		'state'
	],
	#category : 'XLSX-Computation-Checks',
	#package : 'XLSX-Computation-Checks'
}

{ #category : 'initialization' }
XLSXCheckRandom >> initialize [

	super initialize.
	state := 1
]

{ #category : 'accessing' }
XLSXCheckRandom >> nextInteger: aLimit [
	"From 1 to the limit."

	state := state * 16807 \\ 2147483647.
	^ state \\ aLimit + 1
]

{ #category : 'accessing' }
XLSXCheckRandom >> oneOf: aCollection [

	^ aCollection at: (self nextInteger: aCollection size)
]

{ #category : 'accessing' }
XLSXCheckRandom >> shuffle: anArray [

	anArray size to: 2 by: -1 do: [ :index | anArray swap: index with: (self nextInteger: index) ].
	^ anArray
]
