"
I am one member of an archive that an XLSXArchiveWriter writes: its header before the bytes, and its entry in the directory after all of them.

My date is 1 January 1980 unless one is given, so that the same workbook gives the same bytes on any day.

	XLSXArchiveRecord new
		name: 'xl/workbook.xml';
		size: bytes size;
		compressedSize: bytes size;
		writeHeaderOn: writer
"
Class {
	#name : 'XLSXArchiveRecord',
	#superclass : 'Object',
	#instVars : [
		'rawName',
		'flags',
		'method',
		'crc',
		'compressedSize',
		'size',
		'offset',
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
XLSXArchiveRecord >> comment: aByteArray [
	comment := aByteArray
]

{ #category : 'accessing' }
XLSXArchiveRecord >> compressedSize: anInteger [
	compressedSize := anInteger
]

{ #category : 'accessing' }
XLSXArchiveRecord >> crc: anInteger [
	crc := anInteger
]

{ #category : 'accessing' }
XLSXArchiveRecord >> dosDate: anInteger [
	dosDate := anInteger
]

{ #category : 'accessing' }
XLSXArchiveRecord >> dosTime: anInteger [
	dosTime := anInteger
]

{ #category : 'accessing' }
XLSXArchiveRecord >> externalAttributes: anInteger [
	externalAttributes := anInteger
]

{ #category : 'accessing' }
XLSXArchiveRecord >> extra: aByteArray [
	extra := aByteArray
]

{ #category : 'accessing' }
XLSXArchiveRecord >> flags [
	^ flags
]

{ #category : 'accessing' }
XLSXArchiveRecord >> flags: anInteger [
	flags := anInteger
]

{ #category : 'initialization' }
XLSXArchiveRecord >> initialize [
	"The flag says that the name is UTF-8. The version is that of deflated members."

	super initialize.
	flags := 16r0800.
	method := 0.
	crc := compressedSize := size := offset := 0.
	extra := comment := #[  ].
	versionMadeBy := versionNeeded := 20.
	dosTime := 0.
	dosDate := 16r21.
	internalAttributes := externalAttributes := 0
]

{ #category : 'accessing' }
XLSXArchiveRecord >> internalAttributes: anInteger [
	internalAttributes := anInteger
]

{ #category : 'accessing' }
XLSXArchiveRecord >> method: anInteger [
	method := anInteger
]

{ #category : 'accessing' }
XLSXArchiveRecord >> name: aString [

	rawName := aString utf8Encoded
]

{ #category : 'accessing' }
XLSXArchiveRecord >> offset: anInteger [
	offset := anInteger
]

{ #category : 'accessing' }
XLSXArchiveRecord >> rawName: aByteArray [
	rawName := aByteArray
]

{ #category : 'accessing' }
XLSXArchiveRecord >> size: anInteger [
	size := anInteger
]

{ #category : 'accessing' }
XLSXArchiveRecord >> versionMadeBy: anInteger [
	versionMadeBy := anInteger
]

{ #category : 'accessing' }
XLSXArchiveRecord >> versionNeeded: anInteger [
	versionNeeded := anInteger
]

{ #category : 'writing' }
XLSXArchiveRecord >> writeCommonFieldsOn: aWriter [

	aWriter
		nextPut16: flags;
		nextPut16: method;
		nextPut16: dosTime;
		nextPut16: dosDate.
	self writeSizesOn: aWriter
]

{ #category : 'writing' }
XLSXArchiveRecord >> writeDescriptorOn: aWriter [

	aWriter nextPut32: 16r08074B50.
	self writeSizesOn: aWriter
]

{ #category : 'writing' }
XLSXArchiveRecord >> writeEntryOn: aWriter [

	aWriter
		nextPut32: 16r02014B50;
		nextPut16: versionMadeBy;
		nextPut16: versionNeeded.
	self writeCommonFieldsOn: aWriter.
	aWriter
		nextPut16: rawName size;
		nextPut16: extra size;
		nextPut16: comment size;
		nextPut16: 0;
		nextPut16: internalAttributes;
		nextPut32: externalAttributes;
		nextPutSize: offset;
		nextPutAll: rawName;
		nextPutAll: extra;
		nextPutAll: comment
]

{ #category : 'writing' }
XLSXArchiveRecord >> writeHeaderOn: aWriter [

	aWriter
		nextPut32: 16r04034B50;
		nextPut16: versionNeeded.
	self writeCommonFieldsOn: aWriter.
	aWriter
		nextPut16: rawName size;
		nextPut16: 0;
		nextPutAll: rawName
]

{ #category : 'writing' }
XLSXArchiveRecord >> writeSizesOn: aWriter [

	aWriter
		nextPut32: crc;
		nextPutSize: compressedSize;
		nextPutSize: size
]
