# What is kept and what is not supported

## What an edit keeps

A workbook is an archive of parts: one for each sheet, and others for the styles, the charts, the
pictures and so on. An edit writes again only the parts that it concerns. All the others have the
same bytes in the new file, compressed as they were.

| Edit | Parts that change |
| --- | --- |
| Put or clear a value or a formula | The sheet, only at this cell. The styles, when the cell gets a new one. The workbook, when a formula has to be computed again |
| Results that may be wrong | The sheets with these formulas, only at the results. The list of the order of calculation is removed, and Excel makes it again |
| Add or remove rows | The sheet, and each part that names its cells: other sheets, names, tables, comments, charts, drawings |
| Add or remove a sheet | The workbook, its relationships and its content types. The parts that only the removed sheet uses go with it |
| Change a style | The styles, which only grow, and the sheet at this cell |

In a part that changes, the library does not write the XML again. It puts the new text in its place,
so elements and attributes that it does not know stay as they are.

These things stay in the file, though the library has no message for them: charts, pictures, shapes,
comments, pivot tables, slicers, conditional formats, data validations, print settings, protections,
macros and extensions of newer versions of Excel.

## What an edit does not update

- **Digital signatures.** An edit makes a signature invalid, as in Excel. The library does not remove it.
- **Macros.** Their code may name a cell or a sheet that has moved.
- **Texts in formulas.** `INDIRECT("A5")` stays the same when rows move.
- **Places in links.** A link to `Sheet2!A5` stays the same when rows move, as in Excel.
- **Pictures of old values.** A chart keeps the last values that Excel drew, and a pivot table keeps its
  last result, until Excel opens the file.
- **Protections and validations.** The library does not enforce them. It writes a value that Excel would
  not let a user type.
- **The properties of the document**, such as the author, the date and the list of the sheets.

## What is refused

An edit that has no right answer is an `XLSXEditError`, and the workbook stays as it was.
[Editing](editing.md#rows) says when moving rows and removing sheets are refused.

A sheet cannot be renamed or change its place, and columns cannot be added or removed. There is no
message for it yet.

## What is not supported

- **Computing formulas, and running macros.**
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
