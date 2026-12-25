"
I read a ZIP archive that I hold as bytes. I check it before I give anything: the directory, the names, the sizes, and that no two members share bytes.

I do not use ZipArchive of Pharo, because a workbook that is saved must keep the compressed bytes of each part that did not change, and because ZipArchive writes a wrong offset in some archives (https://github.com/pharo-project/pharo/issues/19331). I also read the archives that have this wrong offset.

	(XLSXArchive fromBytes: 'report.xlsx' asFileReference binaryReadStreamContents)
		members collect: [ :each | each name ]
"
Class {
	#name : 'XLSXArchive',
	#superclass : 'Object',
	#instVars : [
		'bytes',
		'members',
		'limits'
	],
	#category : 'XLSX-Package',
	#package : 'XLSX',
	#tag : 'Package'
}

{ #category : 'instance creation' }
XLSXArchive class >> fromBytes: aByteArray [

	^ self fromBytes: aByteArray limits: XLSXLimits new
]

{ #category : 'instance creation' }
XLSXArchive class >> fromBytes: aByteArray limits: aLimits [

	^ self new
		  setBytes: aByteArray limits: aLimits;
		  read
]

{ #category : 'accessing' }
XLSXArchive >> bytes [

	^ bytes
]

{ #category : 'bytes' }
XLSXArchive >> bytesAt: anOffset size: anInteger [

	(anOffset < 0 or: [ anOffset + anInteger > bytes size ]) ifTrue: [ self signalTruncated ].
	^ bytes copyFrom: anOffset + 1 to: anOffset + anInteger
]

{ #category : 'checking' }
XLSXArchive >> checkMembers [
	"Two names that differ only by case are the same part, so that nobody can say which of the two is meant."

	| names previous |
	names := Set new.
	members do: [ :each |
			each checkName.
			limits checkPart: each name size: each size compressedSize: each compressedSize.
			(names includes: each name asLowercase) ifTrue: [
				XLSXFormatError signal: ('The archive has two members named {1}.' format: { each name }) ].
			names add: each name asLowercase ].
	limits checkTotalSize: (members inject: 0 into: [ :sum :each | sum + each size ]).
	previous := nil.
	(members asSortedCollection: [ :a :b | a headerOffset <= b headerOffset ]) do: [ :each |
			(previous isNotNil and: [ previous dataEnd > each headerOffset ]) ifTrue: [
					XLSXDangerousFileError signal: ('The members {1} and {2} of the archive share bytes.' format: {
								 previous name.
								 each name }) ].
			previous := each ]
]

{ #category : 'checking' }
XLSXArchive >> checkSignature [

	(bytes beginsWith: #[ 16rD0 16rCF 16r11 16rE0 16rA1 16rB1 16r1A 16rE1 ]) ifFalse: [ ^ self ].
	(self includesWideName: 'EncryptedPackage') ifTrue: [
		XLSXEncryptedFileError signal: 'The workbook is protected by a password, and this library does not decrypt it.' ].
	XLSXUnsupportedFormatError signal: 'The file is a compound file, such as an .xls workbook, not an .xlsx workbook.'
]

{ #category : 'reading' }
XLSXArchive >> findEndRecord [
	"The offset of the last end of directory record. A comment of 65535 bytes at most follows it."

	bytes size - 22 to: (bytes size - 22 - 16rFFFF max: 0) by: -1 do: [ :offset |
	(self hasSignature: 16r06054B50 at: offset) ifTrue: [ ^ offset ] ].
	^ XLSXFormatError signal: ((bytes beginsWith: #[ 16r50 16r4B 3 4 ])
			   ifTrue: [ 'The ZIP archive has no directory: the file is cut or damaged.' ]
			   ifFalse: [ 'The file is not a workbook: it is not a ZIP archive.' ])
]

{ #category : 'reading' }
XLSXArchive >> findLargeEndRecordBefore: anOffset [
	"The end record of an archive with more than 65535 members or 4 gigabytes. Its locator, at my argument, says where it is."

	| declared |
	declared := self unsigned64At: anOffset + 8.
	{
		declared.
		(anOffset - 56) } do: [ :each | (self hasSignature: 16r06064B50 at: each) ifTrue: [ ^ each ] ].
	^ XLSXFormatError signal: 'The directory of the ZIP archive is missing.'
]

{ #category : 'bytes' }
XLSXArchive >> hasSignature: anInteger at: anOffset [

	^ anOffset >= 0 and: [ anOffset + 4 <= bytes size and: [ (self unsigned32At: anOffset) = anInteger ] ]
]

{ #category : 'testing' }
XLSXArchive >> includesWideName: aString [
	"The names in a compound file have two bytes for each character."

	| wide |
	wide := ByteString streamContents: [ :stream |
			        aString do: [ :each |
					        stream
						        nextPut: each;
						        nextPut: Character null ] ].
	^ bytes asString includesSubstring: wide
]

{ #category : 'initialization' }
XLSXArchive >> initialize [

	super initialize.
	bytes := #[  ].
	members := OrderedCollection new.
	limits := XLSXLimits new
]

{ #category : 'accessing' }
XLSXArchive >> memberNamed: aString [
	"The member with this name, or nil."

	^ members detect: [ :each | each name = aString ] ifNone: [ nil ]
]

{ #category : 'accessing' }
XLSXArchive >> members [
	"In the order of the directory."

	^ members
]

{ #category : 'reading' }
XLSXArchive >> read [

	self checkSignature.
	self readDirectory.
	self checkMembers
]

{ #category : 'reading' }
XLSXArchive >> readDirectory [
	"The offset that the end record gives is wrong when something was written before the archive, and in some archives of Pharo. The place and the size of the directory are right, so I start from them."

	| end count size offset start shift position |
	end := self findEndRecord.
	count := self unsigned16At: end + 10.
	size := self unsigned32At: end + 12.
	offset := self unsigned32At: end + 16.
	((count = 16rFFFF or: [ size = 16rFFFFFFFF or: [ offset = 16rFFFFFFFF ] ]) and: [ self hasSignature: 16r07064B50 at: end - 20 ])
		ifTrue: [
				end := self findLargeEndRecordBefore: end - 20.
				count := self unsigned64At: end + 32.
				size := self unsigned64At: end + 40.
				offset := self unsigned64At: end + 48 ].
	limits checkNumberOfParts: count.
	start := end - size.
	(count = 0 or: [ self hasSignature: 16r02014B50 at: start ]) ifFalse: [
		XLSXFormatError signal: 'The directory of the ZIP archive is not where the archive says.' ].
	shift := start - offset.
	position := start.
	count timesRepeat: [
			| member |
			member := XLSXArchiveMember new archive: self.
			position := member readAt: position.
			member locateDataWithShift: shift before: start.
			members add: member ]
]

{ #category : 'initialization' }
XLSXArchive >> setBytes: aByteArray limits: aLimits [

	bytes := aByteArray.
	limits := aLimits
]

{ #category : 'signalling' }
XLSXArchive >> signalTruncated [

	XLSXFormatError signal: 'The ZIP archive ends too early.'
]

{ #category : 'bytes' }
XLSXArchive >> unsigned16At: anOffset [

	(anOffset < 0 or: [ anOffset + 2 > bytes size ]) ifTrue: [ self signalTruncated ].
	^ (bytes at: anOffset + 1) + ((bytes at: anOffset + 2) bitShift: 8)
]

{ #category : 'bytes' }
XLSXArchive >> unsigned32At: anOffset [

	^ (self unsigned16At: anOffset) + ((self unsigned16At: anOffset + 2) bitShift: 16)
]

{ #category : 'bytes' }
XLSXArchive >> unsigned64At: anOffset [

	^ (self unsigned32At: anOffset) + ((self unsigned32At: anOffset + 4) bitShift: 32)
]
