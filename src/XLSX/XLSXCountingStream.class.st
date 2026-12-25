"
I pass bytes on to a stream, and keep their number and their checksum.

	counting := XLSXCountingStream on: binaryStream.
	counting nextPutAll: bytes.
	counting count.
	counting checksum
"
Class {
	#name : 'XLSXCountingStream',
	#superclass : 'Object',
	#instVars : [
		'stream',
		'count',
		'crc'
	],
	#category : 'XLSX-Package',
	#package : 'XLSX',
	#tag : 'Package'
}

{ #category : 'instance creation' }
XLSXCountingStream class >> on: aStream [

	^ self new setStream: aStream
]

{ #category : 'accessing' }
XLSXCountingStream >> checksum [

	^ crc bitXor: 16rFFFFFFFF
]

{ #category : 'accessing' }
XLSXCountingStream >> count [

	^ count
]

{ #category : 'testing' }
XLSXCountingStream >> isBinary [

	^ true
]

{ #category : 'testing' }
XLSXCountingStream >> isStream [

	^ true
]

{ #category : 'writing' }
XLSXCountingStream >> next: anInteger putAll: aByteArray [

	self next: anInteger putAll: aByteArray startingAt: 1
]

{ #category : 'writing' }
XLSXCountingStream >> next: anInteger putAll: aByteArray startingAt: start [

	crc := CRC
		       update: crc
		       from: start
		       to: start + anInteger - 1
		       in: aByteArray.
	count := count + anInteger.
	stream next: anInteger putAll: aByteArray startingAt: start
]

{ #category : 'writing' }
XLSXCountingStream >> nextPutAll: aByteArray [

	self next: aByteArray size putAll: aByteArray startingAt: 1
]

{ #category : 'accessing' }
XLSXCountingStream >> position [

	^ count
]

{ #category : 'initialization' }
XLSXCountingStream >> setStream: aStream [

	stream := aStream.
	count := 0.
	crc := 16rFFFFFFFF
]
