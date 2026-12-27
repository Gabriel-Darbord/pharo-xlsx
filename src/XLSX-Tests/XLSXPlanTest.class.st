"
I test that a plan says what an edit would do, and why it is not possible, and that asking changes nothing.
"
Class {
	#name : 'XLSXPlanTest',
	#superclass : 'XLSXTestCase',
	#category : 'XLSX-Tests-Tests',
	#package : 'XLSX-Tests',
	#tag : 'Tests'
}

{ #category : 'support' }
XLSXPlanTest >> months [
	"A sheet with a total on the right, one that reads the total, and a name for it."

	^ XLSXBookFixture new
		  rows: '<row r="2"><c r="B2"><v>1</v></c><c r="C2"><v>2</v></c><c r="D2"><f>SUM(B2:C2)</f><v>3</v></c></row>';
		  rows: '<row r="1"><c r="A1"><f>Sheet1!D2</f><v>3</v></c></row>';
		  rows: '<row r="1"><c r="A1"><f>A2+1</f><v>1</v></c></row>';
		  epilogue: '<definedNames><definedName name="total">Sheet1!$D$2</definedName></definedNames>';
		  workbook
]

{ #category : 'tests' }
XLSXPlanTest >> testPartsOfAPlan [
	"A sheet that uses no cell of the other one is not in the list."

	| book plan before |
	book := self months.
	before := book bytes.
	plan := book sheets first planToInsertColumns: 1 before: 'D'.
	self assert: plan partNames asArray equals: #( 'xl/workbook.xml' 'xl/worksheets/sheet1.xml' 'xl/worksheets/sheet2.xml' ).
	self assert: book bytes equals: before
]

{ #category : 'tests' }
XLSXPlanTest >> testPlacesOfAPlan [

	| sheet plan |
	sheet := self months sheets first.
	plan := sheet planToInsertColumns: 2 before: 'D'.
	self assert: (plan placeOf: 'D2') asString equals: 'F2'.
	self assert: (plan placeOf: 'C2:D2') asString equals: 'C2:F2'.
	plan := sheet planToRemoveRowsFrom: 2 to: 3.
	self assert: (plan placeOf: 'A2') equals: nil.
	self assert: (plan placeOf: 'A1:A9') asString equals: 'A1:A7'
]

{ #category : 'tests' }
XLSXPlanTest >> testPlanThatIsNotPossible [
	"The workbook can still be used, and other edits too."

	| book plan before |
	book := self months.
	before := book bytes.
	plan := book sheets first planToRemoveColumnsFrom: 'D' to: 'D'.
	self deny: plan isPossible.
	self assert: (plan refusal beginsWith: 'The column D of the sheet ''Sheet1'' was not removed: the formula').
	self should: [ plan partNames ] raise: XLSXEditError.
	self assertRefused: [ plan run ] in: book because: plan refusal.
	self assert: book bytes equals: before.
	book sheets first removeColumn: 'C'.
	self assert: ((self reread: book) sheets second formulaAt: 'A1') equals: 'Sheet1!C2'
]

{ #category : 'tests' }
XLSXPlanTest >> testPlanThatRunsLater [
	"A plan looks at the workbook when it is asked, and not when it is made."

	| book plan |
	book := self months.
	plan := book sheets first planToRemoveColumnsFrom: 'D' to: 'D'.
	self deny: plan isPossible.
	book sheets second at: 'A1' put: 5.
	self deny: plan isPossible.
	book := XLSXBookFixture new
		        rows: '<row r="1"><c r="A1"><f>D1</f></c><c r="D1"><v>1</v></c></row>';
		        workbook.
	plan := book sheets first planToRemoveColumnsFrom: 'D' to: 'D'.
	self deny: plan isPossible.
	book sheets first at: 'A1' put: 5.
	self assert: plan isPossible.
	self assert: plan refusal equals: nil.
	plan run.
	self assert: (book sheets first at: 'D1') equals: nil
]

{ #category : 'tests' }
XLSXPlanTest >> testPlansOfOtherEdits [

	| book |
	book := self months.
	self deny: (book planToRemoveSheet: book sheets first) isPossible.
	self
		assert: (book planToRemoveSheet: book sheets third) partNames asArray
		equals: #( 'xl/_rels/workbook.xml.rels' 'xl/workbook.xml' 'xl/worksheets/sheet3.xml' ).
	self assert: (book sheets first planToInsertRows: 1 before: 1) isPossible.
	self deny: (book sheets first planToRemoveRowsFrom: 2 to: 2) isPossible.
	self assert: book sheets size equals: 3
]
