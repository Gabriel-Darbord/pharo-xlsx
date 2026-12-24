"
I test the tables of a sheet when its cells change.
"
Class {
	#name : 'XLSXTableTest',
	#superclass : 'XLSXTestCase',
	#category : 'XLSX-Tests-Tests',
	#package : 'XLSX-Tests',
	#tag : 'Tests'
}

{ #category : 'support' }
XLSXTableTest >> table [

	^ self tableOf: (self workbookWithTable: '' formula: '1+1')
]

{ #category : 'support' }
XLSXTableTest >> tableOf: aWorkbook [

	^ aWorkbook sheets first tables first
]

{ #category : 'tests' }
XLSXTableTest >> testHeaderRenamesItsColumn [
	"Excel repairs a workbook where the two are not the same."

	| book |
	book := self workbookWithTable: '' formula: 'SUM(Sales[Name])'.
	book sheets first at: 'C2' put: 'Cost & more'.
	self assert: (self tableOf: (self reread: book)) columnNames asArray equals: #( 'Name' 'Cost & more' )
]

{ #category : 'tests' }
XLSXTableTest >> testHeaderThatCannotChange [

	| sheet |
	sheet := (self workbookWithTable: '' formula: 'SUM(Sales[Name])') sheets first.
	self
		should: [ sheet at: 'B2' put: 'Other' ]
		raise: XLSXEditError
		whoseDescriptionIncludes: 'a formula uses it'
		description: 'The column is used'.
	self
		should: [ sheet at: 'C2' put: 'name' ]
		raise: XLSXEditError
		whoseDescriptionIncludes: 'another column'
		description: 'Two columns with one name'.
	self
		should: [ sheet at: 'C2' put: 5 ]
		raise: XLSXEditError
		whoseDescriptionIncludes: 'string'
		description: 'A number'.
	self
		should: [ sheet clearAt: 'C2' ]
		raise: XLSXEditError
		whoseDescriptionIncludes: 'string'
		description: 'Nothing'.
	self
		should: [ sheet at: 'C2' putFormula: '1+1' ]
		raise: XLSXEditError
		whoseDescriptionIncludes: 'formula'
		description: 'A formula'
]

{ #category : 'tests' }
XLSXTableTest >> testReadTable [

	| table |
	table := self table.
	self assert: table name equals: 'Sales'.
	self assert: table area asString equals: 'B2:C6'.
	self assert: table columnNames asArray equals: #( 'Name' 'Price' ).
	self assert: table hasHeaders.
	self deny: table hasTotals
]

{ #category : 'tests' }
XLSXTableTest >> testTableFollowsItsRows [

	| book sheet table |
	book := self workbookWithTable: '' formula: 'SUM(Sales[Name])'.
	sheet := book sheets first.
	sheet insertRows: 1 before: 1.
	sheet insertRows: 2 before: 5.
	table := self tableOf: (self reread: book).
	self assert: table area asString equals: 'B3:C9'.
	self assert: (table part contents utf8Decoded includesSubstring: '<autoFilter ref="B3:C9"/>').
	sheet removeRowsFrom: 5 to: 8.
	self assert: (self tableOf: (self reread: book)) area asString equals: 'B3:C5'
]

{ #category : 'tests' }
XLSXTableTest >> testTableKeepsItsHeadersAndOneRow [

	| sheet |
	sheet := (self workbookWithTable: '' formula: '1+1') sheets first.
	self should: [ sheet removeRow: 2 ] raise: XLSXEditError.
	self should: [ sheet removeRowsFrom: 3 to: 6 ] raise: XLSXEditError.
	self assert: (sheet at: 'B3') equals: 1
]

{ #category : 'tests' }
XLSXTableTest >> testTotalsDoNotChange [

	| sheet |
	sheet := (self workbookWithTable: ' totalsRowCount="1"' formula: '1+1') sheets first.
	self
		should: [ sheet at: 'C6' put: 5 ]
		raise: XLSXEditError
		whoseDescriptionIncludes: 'totals'
		description: 'The row of the totals'.
	sheet at: 'C5' put: 5.
	self assert: (sheet at: 'C5') equals: 5
]

{ #category : 'support' }
XLSXTableTest >> workbookWithTable: attributes formula: aString [
	"The table Sales has its headers in B2:C2 and its data below."

	^ XLSXBookFixture new
		  sheet: 'Data'
		  with:
			  ('<sheetData><row r="2"><c r="B2" t="inlineStr"><is><t>Name</t></is></c><c r="C2" t="inlineStr"><is><t>Price</t></is></c></row><row r="3"><c r="B3"><v>1</v></c><c r="E3"><f>{1}</f></c></row></sheetData><tableParts count="1"><tablePart r:id="rId1"/></tableParts>'
				   format: { aString });
		  relationshipsOfSheet: 1 are: { ('table' -> '../tables/table1.xml') };
		  part: 'xl/tables/table1.xml'
		  type: 'openxmlformats-officedocument.spreadsheetml.table+xml'
		  contents:
			  ('<table xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" id="1" name="Sales" displayName="Sales" ref="B2:C6"{1}><autoFilter ref="B2:C6"/><tableColumns count="2"><tableColumn id="1" name="Name"/><tableColumn id="2" name="Price"/></tableColumns></table>'
				   format: { attributes });
		  workbook
]
