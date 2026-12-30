Extension { #name : 'XLSXWorkbook' }

{ #category : '*XLSX-Computation' }
XLSXWorkbook >> compute [
	"Compute the formulas that have no result because of an edit, or because nobody computed them yet, and those that depend on the time or on chance. Answer an XLSXComputation, which says what could not be computed. When the file says that its results are old, compute all."

	^ (XLSXComputation of: self)
		  run;
		  yourself
]

{ #category : '*XLSX-Computation' }
XLSXWorkbook >> computeAll [
	"Compute all formulas, whatever results they have. One that cannot be computed loses its result."

	^ (XLSXComputation ofAll: self)
		  run;
		  yourself
]
