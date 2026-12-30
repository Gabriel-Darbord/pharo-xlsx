# What is kept and what is not supported

## What an edit keeps

A workbook is an archive of parts: one for each sheet, and others for the styles, the charts, the
pictures and so on. An edit writes again only the parts that it concerns. All the others have the
same bytes in the new file, compressed as they were.

| Edit | Parts that change |
| --- | --- |
| Put or clear a value or a formula | The sheet, only at this cell. The styles, when the cell gets a new one. The workbook, when a formula has to be computed again |
| Results that may be wrong | The sheets with these formulas, only at the results. The list of the order of calculation is removed, and Excel makes it again |
| Compute the formulas | The sheets with formulas that get another result, only at the results |
| Add or remove rows or columns | The sheet, and each part that names its cells: see below |
| Rename a sheet | The workbook, and each part that names the sheet. The part of the sheet itself only when it names itself |
| Move a sheet | The workbook |
| Add or remove a sheet | The workbook, its relationships and its content types. The parts that only the removed sheet uses go with it |
| Add rows to a table | The table, its sheet, and each part that names all the rows of the table |
| Change a style | The styles, which only grow, and the sheet at this cell |

This is what follows when cells move, when a sheet gets a new name or when a sheet gets another place. "-" says that the
part holds nothing that this edit can make wrong.

| What says where cells are | Rows and columns | Rename | Move a sheet |
| --- | --- | --- | --- |
| Formulas of cells, shared and array formulas | yes | yes | refused when a formula adds up other sheets |
| Names, areas to print and titles to repeat | yes | yes | the number of their sheet |
| Open tab, selected tabs, first tab | - | - | yes |
| Tables, their filters and formulas | yes | yes | - |
| Conditional formats and validations, those of newer versions of Excel too | yes | yes | - |
| Merged cells, protected areas, breaks of pages, ignored errors | yes | - | - |
| Widths, hidden columns, groups, styles of rows and columns | yes | - | - |
| Frozen panes and the filter of the sheet | yes | - | - |
| Selected cells | no: the selection stays at its address, as in Excel | - | - |
| Links to a place | the cell that holds the link | yes | - |
| Comments and their boxes | yes | - | - |
| Controls with a formula, such as a list | yes | yes | - |
| Pictures, shapes and charts on the sheet | yes | - | - |
| Data of charts, texts and pictures that show a cell | yes | yes | - |
| Small charts in cells (sparklines) | yes | yes | - |
| Pivot tables and their source | yes, or refused | yes | - |

In a part that changes, the library does not write the XML again. It puts the new text in its place,
so elements and attributes that it does not know stay as they are.

These things stay in the file, though the library has no message for them: charts, pictures, shapes,
comments, pivot tables, slicers, conditional formats, data validations, print settings, protections,
macros and extensions of newer versions of Excel.

## What an edit does not update

- **Digital signatures.** An edit makes a signature invalid, as in Excel. The library does not remove it.
- **Macros.** The library keeps the code of a macro byte for byte, and does not read it. So it cannot know which cells
  and sheets the code names. After an edit, `Range("C5")` or `Sheets("May")` in the code still says the same, and may mean
  other cells, or no sheet. This is why a sheet cannot be removed from a workbook with macros. The other edits
  are made: look at the code before you move or rename what it uses.
- **Texts in formulas.** `INDIRECT("A5")` and `INDIRECT("May!A5")` stay the same when rows move or when May gets
  another name.
- **Places in links.** A link to `Sheet2!A5` stays the same when rows or columns move, as in Excel. It follows a new name
  of the sheet.
- **Other workbooks.** A reference to another workbook stays as it is, and the library never opens that workbook. A
  workbook that names cells of this one does not learn that they moved.
- **Pictures of old values.** A chart keeps the last values that Excel drew, and a pivot table keeps its
  last result, until Excel opens the file.
- **Protections and validations.** The library does not enforce them. It writes a value that Excel would
  not let a user type.
- **The properties of the document**, such as the author, the date and the list of the sheets.

## What is refused

An edit that has no right answer is an `XLSXEditError`, and the workbook stays as it was.
[A plan](editing.md#when-an-edit-is-refused) says it without trying. These are the reasons.

**A reference would be lost, or have no right text.**

- A formula, a name, a chart or a rule needs cells that go. Excel would write `#REF!`.
- A formula names the same cells of several sheets, as in `SUM(May:July!A1)`, and the change would make it wrong.
- A name without a dollar sign, such as `Sales!A1`, names other cells for each cell that uses it.
- The formula would be longer than Excel allows.
- A new name of a sheet is already in a formula that names a sheet which is not there.

**Cells belong together.**

- The rows or the columns cross an array formula or a pivot table, or an array formula goes to the end of the
  sheet, or gives no area that a sheet can have.
- The sheet has a data table.
- The rows hold the headers or the totals of a table, or the headers of a filter. Or a table would lose all its rows or
  columns.
- A filter has a condition on the column that goes.
- A pivot table counts the columns that change, or a slicer uses a column that goes.
- Excel fills the table from another source, which has its own columns.

**There is no room.** A cell would leave the sheet, whose last cell is `XFD1048576`. The library looks at this before it
makes anything.

**The library does not know enough.**

- The sheet has an element or a part with places in it that the library does not know.
- The workbook has a sheet of the old macros of Excel 4, the history of the changes of a shared workbook, or values
  that another program sends to its cells.
- A sheet cannot be removed from a workbook with macros, or when it has slicers.

**A table cannot grow** when Excel fills it from another source, when a column has an array formula, or when new rows would
cross another table beside it.

**A sheet** cannot have a name that Excel does not accept or that another sheet has, and the last one that can be seen cannot
be removed.

## What is not supported

- **Running macros.** Computing formulas needs [another group](computing.md), which says
  [what it cannot compute](computing.md#what-cannot-be-computed).
- **Files with a password**, and the formats `.xls`, `.xlsb` and `.ods`. They end with a clear error.
- **Making** charts, pictures, comments, conditional formats, data validations, names, array formulas and
  pivot tables.
- **The formats of parts of a text.** The whole text is read. When you put a new text in the cell, it has one
  format.
- **Dates before 1900.** Excel has none, so they are refused.
- **Colours and formats as they show.** The library gives the format of a number, such as `#,##0.00`, and
  the number. It does not make the text that Excel shows.

Files in the strict variant of the standard are read and edited as the others.

## Files of other programs

Some programs write files that do not follow the standard. The library reads what has one meaning, such as
rows without numbers, names of parts in another case or a wrong place in the archive's list. When a file has
two meanings, the library signals an error, because a guess could lose data.
