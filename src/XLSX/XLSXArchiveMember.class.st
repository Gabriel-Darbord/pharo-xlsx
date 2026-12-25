"
I am one member of an XLSXArchive: its name, its sizes, and the place of its compressed bytes in the archive.

	member contents.	""the inflated bytes, checked""
	member readStream.	""the same bytes, a buffer at a time""
"
Class {
	#name : 'XLSXArchiveMember',
	#superclass : 'Object',
	#instVars : [
		'archive',
		'name',
		'rawName',
		'flags',
		'method',
		'crc',
		'compressedSize',
		'size',
		'headerOffset',
		'dataOffset',
		'extra',
		'versionMadeBy',
		'versionNeeded',
		'dosTime',
		'dosDate',
		'externalAttributes',
		'internalAttributes',
		'comment'
	],
	#category : 'XLSX-Package',
	#package : 'XLSX',
	#tag : 'Package'
}

{ #category : 'accessing' }
XLSXArchiveMember >> archive [

	^ archive
]

{ #category : 'initialization' }
XLSXArchiveMember >> archive: anArchive [

	archive := anArchive
]

{ #category : 'checking' }
XLSXArchiveMember >> checkName [
	"A name must stay inside the archive, for the programs that extract it."

	| leaves |
	leaves := (name beginsWith: '/') or: [
		          (name includes: Character null) or: [
			          (name size > 1 and: [ name second = $: ]) or: [ (name splitOn: $/) includes: '..' ] ] ].
	leaves ifTrue: [ XLSXDangerousFileError signal: ('The name {1} leaves the archive.' format: { name printString }) ].
	(flags bitAnd: 1) = 1 ifTrue: [ XLSXEncryptedFileError signal: ('The member {1} of the archive is encrypted.' format: { name }) ]
]

{ #category : 'accessing' }
XLSXArchiveMember >> comment [

	^ comment
]

{ #category : 'reading' }
XLSXArchiveMember >> compressedContents [

	^ archive bytesAt: dataOffset size: compressedSize
]

{ #category : 'accessing' }
XLSXArchiveMember >> compressedSize [

	^ compressedSize
]

{ #category : 'reading' }
XLSXArchiveMember >> contents [
	"All my bytes, inflated and checked."

	| result stream |
	result := ByteArray new: size.
	stream := self readStream.
	stream readInto: result startingAt: 1 count: size.
	stream finish.
	^ result
]

{ #category : 'accessing' }
XLSXArchiveMember >> crc [

	^ crc
]

{ #category : 'accessing' }
XLSXArchiveMember >> dataEnd [

	^ dataOffset + compressedSize
]

{ #category : 'accessing' }
XLSXArchiveMember >> dataOffset [
	"Where my compressed bytes begin in the archive, counted from 0."

	^ dataOffset
]

{ #category : 'reading' }
XLSXArchiveMember >> decodedName [
	"The flag for UTF-8 is often forgotten, so I try it first in any case."

	^ ([ rawName utf8Decoded ]
		   on: ZnCharacterEncodingError
		   do: [ rawName asString ]) copyReplaceAll: '\' with: '/'
]

{ #category : 'accessing' }
XLSXArchiveMember >> dosDate [

	^ dosDate
]

{ #category : 'accessing' }
XLSXArchiveMember >> dosTime [

	^ dosTime
]

{ #category : 'accessing' }
XLSXArchiveMember >> externalAttributes [

	^ externalAttributes
]

{ #category : 'accessing' }
XLSXArchiveMember >> extra [

	^ extra
]

{ #category : 'reading' }
XLSXArchiveMember >> extraFieldsDo: aBlock [
	"Evaluate the block with the identifier and the bytes of each extra field."

	| position |
	position := 1.
	[ position + 3 <= extra size ] whileTrue: [
			| identifier length |
			identifier := (extra at: position) + ((extra at: position + 1) bitShift: 8).
			length := (extra at: position + 2) + ((extra at: position + 3) bitShift: 8).
			position + 3 + length > extra size ifTrue: [ ^ self ].
			aBlock value: identifier value: (extra copyFrom: position + 4 to: position + 3 + length).
			position := position + 4 + length ]
]

{ #category : 'accessing' }
XLSXArchiveMember >> flags [

	^ flags
]

{ #category : 'testing' }
XLSXArchiveMember >> hasHeaderAt: anOffset [

	^ (archive hasSignature: 16r04034B50 at: anOffset) and: [
		  (archive unsigned16At: anOffset + 26) = rawName size and: [ (archive bytesAt: anOffset + 30 size: rawName size) = rawName ] ]
]

{ #category : 'accessing' }
XLSXArchiveMember >> headerOffset [

	^ headerOffset
]

{ #category : 'accessing' }
XLSXArchiveMember >> internalAttributes [

	^ internalAttributes
]

{ #category : 'testing' }
XLSXArchiveMember >> isDirectory [

	^ name endsWith: '/'
]

{ #category : 'reading' }
XLSXArchiveMember >> locateDataWithShift: shift before: limit [
	"Find my compressed bytes, which follow my own header."

	headerOffset := {
		                (headerOffset + shift).
		                headerOffset }
		                detect: [ :each | self hasHeaderAt: each ]
		                ifNone: [
		                XLSXFormatError signal:
			                ('The ZIP archive is damaged: the member {1} is not where the directory says.' format: { name }) ].
	dataOffset := headerOffset + 30 + (archive unsigned16At: headerOffset + 26) + (archive unsigned16At: headerOffset + 28).
	self dataEnd > limit ifTrue: [ archive signalTruncated ]
]

{ #category : 'accessing' }
XLSXArchiveMember >> method [

	^ method
]

{ #category : 'accessing' }
XLSXArchiveMember >> name [
	"My name with slashes, whatever the archive uses."

	^ name
]

{ #category : 'accessing' }
XLSXArchiveMember >> rawName [
	"My name as the bytes in the archive."

	^ rawName
]

{ #category : 'reading' }
XLSXArchiveMember >> readAt: anOffset [
	"Read my entry of the directory, and answer where the next one is."

	| nameSize extraSize commentSize |
	(archive hasSignature: 16r02014B50 at: anOffset) ifFalse: [
		XLSXFormatError signal: 'The directory of the ZIP archive is damaged.' ].
	versionMadeBy := archive unsigned16At: anOffset + 4.
	versionNeeded := archive unsigned16At: anOffset + 6.
	flags := archive unsigned16At: anOffset + 8.
	method := archive unsigned16At: anOffset + 10.
	dosTime := archive unsigned16At: anOffset + 12.
	dosDate := archive unsigned16At: anOffset + 14.
	crc := archive unsigned32At: anOffset + 16.
	compressedSize := archive unsigned32At: anOffset + 20.
	size := archive unsigned32At: anOffset + 24.
	nameSize := archive unsigned16At: anOffset + 28.
	extraSize := archive unsigned16At: anOffset + 30.
	commentSize := archive unsigned16At: anOffset + 32.
	internalAttributes := archive unsigned16At: anOffset + 36.
	externalAttributes := archive unsigned32At: anOffset + 38.
	headerOffset := archive unsigned32At: anOffset + 42.
	rawName := archive bytesAt: anOffset + 46 size: nameSize.
	extra := archive bytesAt: anOffset + 46 + nameSize size: extraSize.
	comment := archive bytesAt: anOffset + 46 + nameSize + extraSize size: commentSize.
	name := self decodedName.
	self readLargeSizes.
	^ anOffset + 46 + nameSize + extraSize + commentSize
]

{ #category : 'reading' }
XLSXArchiveMember >> readLargeSizes [
	"A size that does not fit in 32 bits is in an extra field, in a fixed order."

	self extraFieldsDo: [ :identifier :field |
			identifier = 1 ifTrue: [
					| stream next |
					stream := field readStream.
					next := [ :value |
						        (value = 16rFFFFFFFF and: [ stream size - stream position >= 8 ])
							        ifTrue: [ (stream next: 8) reversed asInteger ]
							        ifFalse: [ value ] ].
					size := next value: size.
					compressedSize := next value: compressedSize.
					headerOffset := next value: headerOffset ] ]
]

{ #category : 'reading' }
XLSXArchiveMember >> readStream [

	^ XLSXMemberStream on: self
]

{ #category : 'accessing' }
XLSXArchiveMember >> size [

	^ size
]

{ #category : 'accessing' }
XLSXArchiveMember >> versionMadeBy [

	^ versionMadeBy
]

{ #category : 'accessing' }
XLSXArchiveMember >> versionNeeded [

	^ versionNeeded
]
