"
I inflate one member of an archive, a buffer at a time. I check that it has the size and the checksum that the archive gives, so that a member cannot grow beyond what the limits allowed.

	stream := member readStream.
	buffer := ByteArray new: 65536.
	[ (count := stream readInto: buffer startingAt: 1 count: buffer size) > 0 ]
		whileTrue: [ self handle: buffer upTo: count ]
"
Class {
	#name : 'XLSXMemberStream',
	#superclass : 'Object',
	#instVars : [
		'member',
		'inflater',
		'remaining',
		'crc'
	],
	#category : 'XLSX-Package',
	#package : 'XLSX',
	#tag : 'Package'
}

{ #category : 'instance creation' }
XLSXMemberStream class >> on: aMember [

	^ self new setMember: aMember
]

{ #category : 'checking' }
XLSXMemberStream >> checkEnd [

	(crc bitXor: 16rFFFFFFFF) = member crc ifFalse: [ self signalDamaged ]
]

{ #category : 'checking' }
XLSXMemberStream >> finish [
	"Check that the member has no more bytes than the archive says."

	| more |
	remaining = 0 ifFalse: [ self signalDamaged ].
	more := [ inflater next ]
		        on: Error , PrimitiveFailed
		        do: [ self signalDamaged ].
	more ifNotNil: [ self signalDamaged ]
]

{ #category : 'reading' }
XLSXMemberStream >> readInto: aByteArray startingAt: start count: anInteger [
	"Put up to so many bytes in the array, and answer how many. Zero means that I am at my end."

	| count |
	count := [ inflater readInto: aByteArray startingAt: start count: (anInteger min: remaining) ]
		         on: Error , PrimitiveFailed
		         do: [ self signalDamaged ].
	(count = 0 and: [ remaining > 0 and: [ anInteger > 0 ] ]) ifTrue: [ self signalDamaged ].
	crc := CRC
		       update: crc
		       from: start
		       to: start + count - 1
		       in: aByteArray.
	remaining := remaining - count.
	remaining = 0 ifTrue: [ self checkEnd ].
	^ count
]

{ #category : 'initialization' }
XLSXMemberStream >> setMember: aMember [

	member := aMember.
	remaining := member size.
	crc := 16rFFFFFFFF.
	inflater := self streamClass on: member archive bytes from: member dataOffset + 1 to: member dataEnd
]

{ #category : 'signalling' }
XLSXMemberStream >> signalDamaged [

	XLSXFormatError signal:
		('The part {1} is damaged: its bytes do not have the size or the checksum that the archive gives.' format: { member name })
]

{ #category : 'initialization' }
XLSXMemberStream >> streamClass [

	member method = 0 ifTrue: [ ^ ReadStream ].
	member method = 8 ifTrue: [ ^ FastInflateStream ].
	^ XLSXUnsupportedFormatError signal:
		  ('The member {1} is compressed with the method {2}, which this library does not know.' format: {
				   member name.
				   member method })
]
