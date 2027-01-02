# Changelog

## Unreleased

### Added

- Read the values, dates, formulas, styles, names, tables, merged cells and hidden sheets of
  `.xlsx` and `.xlsm` files.
- Read a large sheet row by row, without keeping its rows in memory.
- Refuse broken, encrypted and dangerous files with an error that says what is wrong.
- Put and clear values and formulas, and change styles. The parts that an edit does not touch are
  written back byte for byte.
- Add and remove rows, columns and sheets, rename a sheet and give it another place. The formulas, names, tables, charts and comments that name a moved
  cell follow, or the change is refused.
- Add rows to a table, with its totals, its filter and the formulas of its columns.
- Ask for the plan of an edit: whether it is possible, why not, and which parts it changes.
- Remove the results of formulas that may be wrong after an edit, and ask Excel to compute them.
- Compute the formulas of a workbook, with the group `Computation`: all of them, or only those that an edit
  concerns. Ask which ones have no result, and why.
- Give a computation its time and its random numbers.
- Write new workbooks with styles, formats, widths, frozen rows, filters, tables, links, merged cells
  and formulas.
- Write a large sheet row by row.
- Put collections of rows and dictionaries in a sheet, and read a sheet as arrays or dictionaries.
- Show the sheets of a workbook as tables in the inspector.
