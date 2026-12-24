"
I deflate like ZipWriteStream, but I look less far for repetitions. The XML of a sheet repeats itself so much that the files are about as small, and they are written several times faster.

	stream := XLSXDeflateStream on: binaryStream.
	stream nextPutAll: bytes; finish
"
Class {
	#name : 'XLSXDeflateStream',
	#superclass : 'ZipWriteStream',
	#category : 'XLSX-Package',
	#package : 'XLSX',
	#tag : 'Package'
}

{ #category : 'accessing' }
XLSXDeflateStream >> goodMatchLength [

	^ 32
]

{ #category : 'accessing' }
XLSXDeflateStream >> hashChainLength [

	^ 16
]
