"
I run the examples of a page of the documentation, so that they stay true. The examples of a page run one after the other in one folder, and share their variables, as in a Playground. A comment such as ""=> 42"" after a line says what the line answers, and I compare it.

	XLSXExamples run: { 'README.md' asFileReference } in: '/tmp/examples' asFileReference
"
Class {
	#name : 'XLSXExamples',
	#superclass : 'Object',
	#instVars : [
		'page',
		'code',
		'count'
	],
	#category : 'XLSX-Checks-Checks',
	#package : 'XLSX-Checks',
	#tag : 'Checks'
}

{ #category : 'checking' }
XLSXExamples class >> run: pages in: aFolder [
	"Each page gets an empty folder."

	pages do: [ :each |
			| folder examples |
			folder := aFolder / each basenameWithoutExtension.
			folder ensureDeleteAll.
			folder ensureCreateDirectory.
			examples := self new setPage: each folder: folder.
			examples run.
			Transcript
				show: ('{1}: {2} results are as written' format: {
								 each basename.
								 examples count });
				cr;
				flush ]
]

{ #category : 'private' }
XLSXExamples >> blocks [
	"The blocks of Pharo code, without the one that loads the project."

	| lines blocks block |
	lines := (page readStreamDo: [ :stream | stream upToEnd ]) lines.
	blocks := OrderedCollection new.
	lines do: [ :each |
			each = '```smalltalk'
				ifTrue: [ block := OrderedCollection new ]
				ifFalse: [
						each = '```'
							ifTrue: [
									block ifNotNil: [ blocks add: (String cr join: block) ].
									block := nil ]
							ifFalse: [ block ifNotNil: [ block add: each ] ] ] ].
	^ blocks reject: [ :each | each includesSubstring: 'Metacello new' ]
]

{ #category : 'accessing' }
XLSXExamples >> code [
	"The examples of the page as one script."

	^ code
]

{ #category : 'private' }
XLSXExamples >> codeIn: aFolder [
	"The names of files are in the folder."

	| script |
	script := String streamContents: [ :stream |
			          self blocks do: [ :each | stream << (self withExpectations: each) ] separatedBy: [
					          stream
						          << '.';
						          cr ] ].
	script := script copyWithRegex: '''[^''/]+'' asFileReference' matchesTranslatedUsing: [ :match |
			          '''{1}/{2}' format: {
					          aFolder fullName.
					          match allButFirst } ].
	^ '| {1} | {2}' format: {
			  (' ' join: (self variablesOf: script)).
			  script }
]

{ #category : 'accessing' }
XLSXExamples >> count [
	"How many results were compared."

	^ count
]

{ #category : 'running' }
XLSXExamples >> expect: aString from: anObject [
	"The examples send me this."

	count := count + 1.
	anObject printString = aString ifFalse: [
			self error: ('{1} is written, but the answer is {2}' format: {
						 aString.
						 anObject printString }) ]
]

{ #category : 'running' }
XLSXExamples >> run [

	[
		OpalCompiler new
			source: code;
			receiver: self;
			evaluate ]
		on: Error
		do: [ :error |
				self error: ('An example of {1} fails: {2}' format: {
							 page basename.
							 error description }) ]
]

{ #category : 'initialization' }
XLSXExamples >> setPage: aFileReference folder: aFolder [

	page := aFileReference.
	count := 0.
	code := self codeIn: aFolder
]

{ #category : 'private' }
XLSXExamples >> variablesOf: aString [
	"The variables that the code gives a value at the start of a line."

	| variables |
	variables := Set new.
	aString lines
		select: [ :each | each matchesRegex: '[a-zA-Z]+ \:= .*' ]
		thenDo: [ :each | variables add: (each copyUpTo: Character space) ].
	^ variables
]

{ #category : 'private' }
XLSXExamples >> withExpectations: aString [
	"A line that ends with a comment such as => 3 compares what it answers."

	^ String cr join: (aString lines collect: [ :each |
				   | parts |
				   parts := '"=> ' split: each.
				   parts size = 1
					   ifTrue: [ each ]
					   ifFalse: [
							   'self expect: {1} from: ({2}).' format: {
									   parts second allButLast printString.
									   (parts first trimRight: [ :char | char = $. or: [ char isSeparator ] ]) } ] ])
]
