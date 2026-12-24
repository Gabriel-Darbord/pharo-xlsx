# Changelog

## Unreleased

### Added

- Read the values, dates, formulas, styles, names, tables, merged cells and hidden sheets of
  `.xlsx` and `.xlsm` files.
- Read a large sheet row by row, without keeping its rows in memory.
- Refuse broken, encrypted and dangerous files with an error that says what is wrong.
- Put and clear values and formulas, and change styles. The parts that an edit does not touch are
  written back byte for byte.
- Add and remove rows and sheets. The formulas, names, tables, charts and comments that name a moved
  cell follow, or the change is refused.
- Remove the results of formulas that may be wrong after an edit, and ask Excel to compute them.
- Write new workbooks with styles, formats, widths, frozen rows, filters, tables, links, merged cells
  and formulas.
- Write a large sheet row by row.
- Put collections of rows and dictionaries in a sheet, and read a sheet as arrays or dictionaries.
- Show the sheets of a workbook as tables in the inspector.
