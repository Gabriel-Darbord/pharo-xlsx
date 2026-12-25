"
I write a ZIP archive on a binary stream. I count the bytes myself, so the offsets of the directory are right on any stream, and the stream does not need to go back.

	writer := XLSXArchiveWriter on: stream.
	writer copyMember: member.	""the same compressed bytes""
	writer addMemberNamed: 'xl/workbook.xml' contents: bytes.
	writer addMemberNamed: 'xl/worksheets/sheet1.xml' streamDo: [ :out | out nextPutAll: bytes ].
	writer finish
"
Class {
	#name : 'XLSXArchiveWriter',
	#superclass : 'Object',
	#instVars : [
		'stream',
		'offset',
		'entries'
	],
	#category : 'XLSX-Package',
	#package : 'XLSX',
	#tag : 'Package'
}

{ #category : 'instance creation' }
XLSXArchiveWriter class >> on: aBinaryStream [

	^ self new setStream: aBinaryStream
]

{ #category : 'writing' }
XLSXArchiveWriter >> addMemberNamed: aString contents: aByteArray [
	"Compress the bytes, unless that makes them longer."

	| record compressed |
	compressed := self deflated: aByteArray.
	record := XLSXArchiveRecord new.
	record
		name: aString;
		crc: ((CRC
				  update: 16rFFFFFFFF
				  from: 1
				  to: aByteArray size
				  in: aByteArray) bitXor: 16rFFFFFFFF);
		size: aByteArray size;
		offset: offset.
	compressed size < aByteArray size
		ifTrue: [ record method: 8 ]
		ifFalse: [
				record method: 0.
				compressed := aByteArray ].
	record compressedSize: compressed size.
	record writeHeaderOn: self.
	self nextPutAll: compressed.
	entries add: record
]

{ #category : 'writing' }
XLSXArchiveWriter >> addMemberNamed: aString streamDo: aBlock [
	"Compress what the block writes on the stream it gets, without holding it. The sizes follow the bytes, in a descriptor."

	| record compressed plain deflater |
	record := XLSXArchiveRecord new.
	record
		name: aString;
		method: 8;
		flags: (record flags bitOr: 8);
		offset: offset.
	record writeHeaderOn: self.
	compressed := XLSXCountingStream on: self.
	deflater := XLSXDeflateStream on: compressed.
	plain := XLSXCountingStream on: deflater.
	aBlock value: plain.
	deflater finish.
	record
		crc: plain checksum;
		size: plain count;
		compressedSize: compressed count.
	record writeDescriptorOn: self.
	entries add: record
]

{ #category : 'writing' }
XLSXArchiveWriter >> copyMember: aMember [
	"Write the member with the same compressed bytes. A descriptor after the bytes is not needed, as the sizes are known."

	| record |
	record := self recordFor: aMember.
	record writeHeaderOn: self.
	self nextPutAll: aMember compressedContents.
	entries add: record
]

{ #category : 'private' }
XLSXArchiveWriter >> deflated: aByteArray [

	^ ByteArray streamContents: [ :compressed |
			  (XLSXDeflateStream on: compressed)
				  nextPutAll: aByteArray;
				  finish ]
]

{ #category : 'private' }
XLSXArchiveWriter >> extraOf: aMember [
	"The extra field of large sizes has the old offset, and I only write sizes that fit without it."

	^ ByteArray streamContents: [ :extra |
			  aMember extraFieldsDo: [ :identifier :field |
					  identifier = 1 ifFalse: [
							  {
								  identifier.
								  field size } do: [ :each |
									  extra
										  nextPut: (each bitAnd: 255);
										  nextPut: (each bitShift: -8) ].
							  extra nextPutAll: field ] ] ]
]

{ #category : 'writing' }
XLSXArchiveWriter >> finish [
	"Write the directory and the end of the archive."

	| start size |
	start := offset.
	entries do: [ :each | each writeEntryOn: self ].
	size := offset - start.
	entries size >= 16rFFFF ifTrue: [
		XLSXUnsupportedFormatError signal: 'The library does not write an archive of more than 65534 members.' ].
	self
		nextPut32: 16r06054B50;
		nextPut16: 0;
		nextPut16: 0;
		nextPut16: entries size;
		nextPut16: entries size;
		nextPutSize: size;
		nextPutSize: start;
		nextPut16: 0
]

{ #category : 'bytes' }
XLSXArchiveWriter >> next: anInteger putAll: aByteArray startingAt: start [

	stream next: anInteger putAll: aByteArray startingAt: start.
	offset := offset + anInteger
]

{ #category : 'bytes' }
XLSXArchiveWriter >> nextPut16: anInteger [

	self nextPutAll: (ByteArray with: (anInteger bitAnd: 255) with: ((anInteger bitShift: -8) bitAnd: 255))
]

{ #category : 'bytes' }
XLSXArchiveWriter >> nextPut32: anInteger [

	self
		nextPut16: (anInteger bitAnd: 16rFFFF);
		nextPut16: (anInteger bitShift: -16)
]

{ #category : 'bytes' }
XLSXArchiveWriter >> nextPutAll: aByteArray [

	self next: aByteArray size putAll: aByteArray startingAt: 1
]

{ #category : 'bytes' }
XLSXArchiveWriter >> nextPutSize: anInteger [
	"A size or a place. The largest number of 32 bits has another meaning there."

	anInteger >= 16rFFFFFFFF ifTrue: [
		XLSXUnsupportedFormatError signal: 'The library does not write a part or an archive of 4 gigabytes or more.' ].
	self nextPut32: anInteger
]

{ #category : 'private' }
XLSXArchiveWriter >> recordFor: aMember [

	| record |
	record := XLSXArchiveRecord new.
	record
		rawName: aMember rawName;
		versionMadeBy: aMember versionMadeBy;
		versionNeeded: (aMember versionNeeded min: 20);
		flags: (aMember flags bitClear: 8);
		method: aMember method;
		dosTime: aMember dosTime;
		dosDate: aMember dosDate;
		crc: aMember crc;
		compressedSize: aMember compressedSize;
		size: aMember size;
		internalAttributes: aMember internalAttributes;
		externalAttributes: aMember externalAttributes;
		extra: (self extraOf: aMember);
		comment: aMember comment;
		offset: offset.
	^ record
]

{ #category : 'initialization' }
XLSXArchiveWriter >> setStream: aBinaryStream [

	stream := aBinaryStream.
	offset := 0.
	entries := OrderedCollection new
]
