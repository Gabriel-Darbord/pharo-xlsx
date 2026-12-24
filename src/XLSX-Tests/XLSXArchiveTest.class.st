"
I test the reading and the writing of ZIP archives, with archives that are cut, damaged or dangerous. For example, #testCopiedMemberKeepsItsBytes copies a member from an archive to another one.
"
Class {
	#name : 'XLSXArchiveTest',
	#superclass : 'TestCase',
	#category : 'XLSX-Tests-Package',
	#package : 'XLSX-Tests',
	#tag : 'Package'
}

{ #category : 'helpers' }
XLSXArchiveTest >> archiveOf: associations [
	"The bytes of an archive with these names and texts."

	^ ByteArray streamContents: [ :stream |
			  | writer |
			  writer := XLSXArchiveWriter on: stream.
			  associations do: [ :each | writer addMemberNamed: each key contents: each value utf8Encoded ].
			  writer finish ]
]

{ #category : 'helpers' }
XLSXArchiveTest >> repetition [

	^ String streamContents: [ :stream | 200 timesRepeat: [ stream << 'the same words ' ] ]
]

{ #category : 'helpers' }
XLSXArchiveTest >> small [

	^ self archiveOf: {
			  ('a.txt' -> 'first').
			  ('b/c.txt' -> self repetition) }
]

{ #category : 'tests - writing' }
XLSXArchiveTest >> testCopiedMemberKeepsItsBytes [

	| member bytes copy |
	member := (XLSXArchive fromBytes: self small) memberNamed: 'b/c.txt'.
	bytes := ByteArray streamContents: [ :stream |
			         (XLSXArchiveWriter on: stream)
				         copyMember: member;
				         finish ].
	copy := (XLSXArchive fromBytes: bytes) memberNamed: 'b/c.txt'.
	self assert: copy compressedContents equals: member compressedContents.
	self assert: copy contents asString equals: self repetition
]

{ #category : 'tests - reading' }
XLSXArchiveTest >> testPharoReadsTheArchive [

	| zip |
	zip := ZipArchive new readFrom: self small readStream.
	self assert: (zip memberNamed: 'b/c.txt') contents equals: self repetition
]

{ #category : 'tests - reading' }
XLSXArchiveTest >> testReadsAShiftedDirectoryOffset [
	"The archives of issue 19331 of Pharo say that their directory starts 4 bytes after its place."

	| bytes |
	bytes := self small.
	bytes at: bytes size - 5 put: (bytes at: bytes size - 5) + 4.
	self assert: ((XLSXArchive fromBytes: bytes) memberNamed: 'a.txt') contents asString equals: 'first'
]

{ #category : 'tests - reading' }
XLSXArchiveTest >> testReadsAnArchiveAfterOtherBytes [

	| bytes |
	bytes := 'PK, these bytes are not of the archive' asByteArray , self small.
	self assert: ((XLSXArchive fromBytes: bytes) memberNamed: 'a.txt') contents asString equals: 'first'
]

{ #category : 'tests - reading' }
XLSXArchiveTest >> testReadsAnArchiveOfPharo [

	| zip bytes |
	zip := ZipArchive new.
	zip addDeflateString: self repetition as: 'b/c.txt'.
	bytes := ByteArray streamContents: [ :stream | zip writeTo: stream ].
	self assert: ((XLSXArchive fromBytes: bytes) memberNamed: 'b/c.txt') contents asString equals: self repetition
]

{ #category : 'tests - reading' }
XLSXArchiveTest >> testReadsWhatItWrites [

	| archive |
	archive := XLSXArchive fromBytes: self small.
	self assertCollection: (archive members collect: [ :each | each name ]) hasSameElements: #( 'a.txt' 'b/c.txt' ).
	self assert: (archive memberNamed: 'a.txt') contents asString equals: 'first'.
	self assert: (archive memberNamed: 'b/c.txt') contents asString equals: self repetition
]

{ #category : 'tests - refusing' }
XLSXArchiveTest >> testRefusesABomb [

	| bytes |
	bytes := ByteArray streamContents: [ :stream |
			         (XLSXArchiveWriter on: stream)
				         addMemberNamed: 'zeros' contents: (ByteArray new: 3000000);
				         finish ].
	self should: [ (XLSXArchive fromBytes: bytes) members first contents ] raise: XLSXDangerousFileError
]

{ #category : 'tests - refusing' }
XLSXArchiveTest >> testRefusesADamagedMember [

	| archive bytes offset |
	bytes := self small.
	archive := XLSXArchive fromBytes: bytes.
	offset := (archive memberNamed: 'a.txt') dataOffset.
	bytes at: offset + 2 put: 0.
	self should: [ (archive memberNamed: 'a.txt') contents ] raise: XLSXFormatError
]

{ #category : 'tests - refusing' }
XLSXArchiveTest >> testRefusesAMemberThatLiesAboutItsSize [
	"The size of the directory says 1 byte, and the member gives 3000."

	| bytes directory |
	bytes := self archiveOf: { ('b' -> self repetition) }.
	directory := bytes size - 22 - 47.
	self assert: (bytes copyFrom: directory + 1 to: directory + 2) asString equals: 'PK'.
	bytes
		at: directory + 25 put: 1;
		at: directory + 26 put: 0.
	self should: [ (XLSXArchive fromBytes: bytes) members first contents ] raise: XLSXError
]

{ #category : 'tests - refusing' }
XLSXArchiveTest >> testRefusesAPathThatLeavesTheArchive [

	#( '../a.xml' 'xl/../../a.xml' '/etc/a.xml' 'C:\a.xml' '..\a.xml' ) do: [ :name |
		self should: [ XLSXArchive fromBytes: (self archiveOf: { (name -> 'x') }) ] raise: XLSXDangerousFileError ]
]

{ #category : 'tests - refusing' }
XLSXArchiveTest >> testRefusesCutArchives [

	| bytes |
	bytes := self small.
	1 to: bytes size - 1 do: [ :size | self should: [ XLSXArchive fromBytes: (bytes first: size) ] raise: XLSXError ]
]

{ #category : 'tests - refusing' }
XLSXArchiveTest >> testRefusesMoreThanTheLimits [

	| limits |
	limits := XLSXLimits new
		          maximumPartSize: 100;
		          yourself.
	self should: [ XLSXArchive fromBytes: self small limits: limits ] raise: XLSXDangerousFileError.
	limits := XLSXLimits new
		          maximumParts: 1;
		          yourself.
	self should: [ XLSXArchive fromBytes: self small limits: limits ] raise: XLSXDangerousFileError
]

{ #category : 'tests - refusing' }
XLSXArchiveTest >> testRefusesOtherFiles [

	self should: [ XLSXArchive fromBytes: #[  ] ] raise: XLSXFormatError.
	self should: [ XLSXArchive fromBytes: 'name;age' asByteArray ] raise: XLSXFormatError.
	self
		should: [ XLSXArchive fromBytes: #[ 16rD0 16rCF 16r11 16rE0 16rA1 16rB1 16r1A 16rE1 ] , (ByteArray new: 600) ]
		raise: XLSXUnsupportedFormatError
]

{ #category : 'tests - refusing' }
XLSXArchiveTest >> testRefusesTwoMembersWithOneName [

	self
		should: [
				XLSXArchive fromBytes: (self archiveOf: {
							 ('xl/a.xml' -> 'x').
							 ('xl/a.xml' -> 'y') }) ]
		raise: XLSXFormatError
]

{ #category : 'tests - writing' }
XLSXArchiveTest >> testWritesAChecksumOfAllOnes [
	"The largest number of 32 bits means a large archive in a size, but not in a checksum. These four bytes have it."

	| bytes |
	bytes := ByteArray streamContents: [ :stream |
			         (XLSXArchiveWriter on: stream)
				         addMemberNamed: 'ones' contents: #[ 255 255 255 255 ];
				         finish ].
	self assert: (XLSXArchive fromBytes: bytes) members first crc equals: 16rFFFFFFFF.
	self assert: (XLSXArchive fromBytes: bytes) members first contents equals: #[ 255 255 255 255 ]
]

{ #category : 'tests - writing' }
XLSXArchiveTest >> testWritesAMemberFromABlock [

	| bytes |
	bytes := ByteArray streamContents: [ :stream |
			         (XLSXArchiveWriter on: stream)
				         addMemberNamed: 'numbers'
				         streamDo: [ :out | 1 to: 50000 do: [ :each | out nextPutAll: each printString asByteArray ] ];
				         addMemberNamed: 'after' contents: #[ 1 2 ];
				         finish ].
	self
		assert: ((XLSXArchive fromBytes: bytes) memberNamed: 'numbers') contents asString
		equals: (String streamContents: [ :stream | 1 to: 50000 do: [ :each | stream print: each ] ]).
	self assert: ((XLSXArchive fromBytes: bytes) memberNamed: 'after') contents equals: #[ 1 2 ]
]
