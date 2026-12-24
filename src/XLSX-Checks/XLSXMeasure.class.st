"
I measure how long a block takes, and how many bytes the memory of the image grows while it runs. I look at the memory often, so that I see its largest size and not the one at the end.

	(XLSXMeasure of: [ (1 to: 1000000) asArray ]) growth
"
Class {
	#name : 'XLSXMeasure',
	#superclass : 'Object',
	#instVars : [
		'duration',
		'growth',
		'startSize',
		'peakSize',
		'isDone'
	],
	#category : 'XLSX-Checks',
	#package : 'XLSX-Checks'
}

{ #category : 'instance creation' }
XLSXMeasure class >> of: aBlock [

	^ self new
		  measure: aBlock;
		  yourself
]

{ #category : 'accessing' }
XLSXMeasure >> duration [

	^ duration
]

{ #category : 'accessing' }
XLSXMeasure >> growth [
	"In bytes."

	^ growth
]

{ #category : 'private' }
XLSXMeasure >> look [

	peakSize := peakSize max: self memorySize
]

{ #category : 'measuring' }
XLSXMeasure >> measure: aBlock [

	Smalltalk garbageCollect.
	startSize := peakSize := self memorySize.
	isDone := false.
	[
		[ isDone ] whileFalse: [
				self look.
				20 milliSeconds wait ] ] forkAt: Processor userInterruptPriority.
	duration := [ aBlock ensure: [ isDone := true ] ] timeToRun.
	self look.
	growth := peakSize - startSize
]

{ #category : 'private' }
XLSXMeasure >> memorySize [
	"The bytes that the virtual machine took from the system."

	^ Smalltalk vm parameterAt: 3
]

{ #category : 'printing' }
XLSXMeasure >> printOn: aStream [

	aStream
		print: duration asMilliSeconds;
		nextPutAll: ' ms, the image grew by ';
		print: growth // 1000000;
		nextPutAll: ' MB'
]
