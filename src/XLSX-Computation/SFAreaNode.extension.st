Extension { #name : 'SFAreaNode' }

{ #category : '*XLSX-Computation' }
SFAreaNode >> withWrappingAddresses [

	^ self withFirst: (XLSXWrappingAddress from: first) last: (last ifNotNil: [ XLSXWrappingAddress from: last ])
]
