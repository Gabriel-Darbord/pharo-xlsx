# Checks

The tests of the package `XLSX-Tests` need no file. The checks of this page compare the library with
other programs, on the files that Apache POI is tested with. CI runs them on each change: all the files
on Pharo 14, and a sample on Pharo 13 and 15.

## Run them

They need Java 17, Maven, Python 3.12, Docker, and an image with the group `Computation-Checks`.

```sh
scripts/fetch-poi-files.sh
scripts/fetch-schemas.sh
python3 -m venv venv && venv/bin/pip install -r checks/requirements.txt
PYTHON=venv/bin/python PHARO="pharo Pharo.image" scripts/check.sh work
```

`scripts/check.sh work 10` takes one file out of ten, and a tenth of the random edits. Without Docker, `LIBREOFFICE=no`
leaves out the comparison with LibreOffice.

The files of POI are fetched at one commit, and the schemas come from Ecma International with their
checksums. This repository holds neither.

## What is compared

**Reading.** For the 354 `.xlsx` and 14 `.xlsm` files, the library and openpyxl 3.1.5 each write what they
read: sheets, names, values, types, dates, formulas and formats of all the cells. The two must say the
same. Where they do not, Apache POI is the judge.
[known-differences.tsv](../checks/known-differences.tsv) has each difference with the judgement and the
reason. A new difference makes the check fail, and so does a line that is not true any more. A file that
openpyxl cannot open is compared with POI.

**Editing.** In each file that opens, one cell gets a number, a string and a formula, and one empty cell
gets a value: four copies. A script compares each copy with the original. Every other part has the same
bytes, and the XML of the sheet differs only at the cell and at the results that were removed. openpyxl
reads the new value, and all the old ones.

**Rows, columns, sheets and tables.** On each file, the check tries nine operations, one for each copy: add and remove
rows, add and remove columns, add, remove, rename and move a sheet, and add rows to a table. When one place is
refused, it tries others. [outcomes.tsv](../checks/outcomes.tsv) has each operation that is refused, that has nothing to
do or whose file cannot be read, with the reason. An outcome that is not in the list makes the check fail, and so does
one that is not true any more. So a library that refuses more than it should does not pass.

- After each refusal, the workbook must say the same as one that was just opened, and the next file that it writes must
  have the same bytes as one without the refused edit.
- In a copy, a script moves all that openpyxl reads in the original with its own rules, and expects to read the
  same: values, formulas, styles, names, tables, merged cells, rules, links, comments, drawings, charts, widths and the
  order of the sheets. The relationships lead to parts that are there. A part that names nothing that moved has the same
  bytes.

**Random edits.** 2,500 workbooks with ten edits each are made from a seed. `workbook_model.py` is another program that gives each
cell, row, column and sheet an identity of its own. It says what must be in the file at the end, which edits must be
refused, and which results of formulas must be gone. A script reads the XML of the file for this, and compares
what openpyxl 3.1.5 and Apache POI 5.5.1 read too. The parts that the model says are the same must have the same bytes.
In the model, the cells of a table must also still have the formula of their column.

**The same edits with Apache POI.** POI moves rows and columns, and renames, moves and removes sheets, in 700 simple
workbooks. The library makes the same edits, and POI reads both. POI leaves some things that the library does.
`compare_poi.py` names them, and accepts no other difference:

- POI writes whole rows and columns as cells: `$A:$A` becomes `$A$1:$A$1048576`.
- It drops merged cells that lose a row or a column, and does not make those larger that get one.
- It does not give the new name of a sheet to a name that belongs to another sheet.
- It removes cells that a formula needs, and the formula then has `#REF!`. The library refuses the edit.

<a id="computed-results"></a>
**Computed results.** The library computes all the formulas of the files of POI, and compares the results with those that
Excel stored. [known-results.tsv](../checks/known-results.tsv) has each cell that differs, with both results and
the reason. The numbers may differ in the last digits.

All these computations, and those of LibreOffice, happen at one time, 10:43:55 on 25 October 2019, and in the library the
random numbers are the same each time. So the results of `NOW` and `TODAY` are compared too. One file has results that
were stored at this time.

Then three times five inputs of each file change at random, and the library computes what the edits concern. The file that
it writes is checked in three ways:

- The library opens it and computes all of it. Each result must be the same, or an edit computed too little.
- LibreOffice opens it, computes all of it, and must find the same results.
  [known-computed.tsv](../checks/known-computed.tsv) has each cell that differs, with the reason. A cell that has
  a result in one of the two only is there too. When LibreOffice does what Excel does not, the list says so.
  One more workbook has a wrong result on purpose: LibreOffice must correct it, which shows that it does not
  repeat the results of the file.
- openpyxl and POI read it, and must read the same results as the library. openpyxl alone reads some values in another way,
  such as a negative number with a format of dates.

LibreOffice runs at one version, in the container of [checks/libreoffice](../checks/libreoffice/Dockerfile).

**Time and memory.** Sheets that double in size have array formulas which all cross each other, or one formula with up to
10,000 references. The time of an edit may not grow with the square of the size, and the image may not grow by
200 MB. Array formulas that cover a whole sheet, or cells that no sheet has, must be refused in the same time as small
ones. The check prints each time and size.

**Writing.** 200 workbooks are made at random from a seed, with every kind of value, styles, formats,
widths, frozen rows, filters, links, tables and merged cells. openpyxl must read what was put in, and
nothing more.

**Schemas.** Each part of the workbooks of the two random checks must be valid for the schemas of ECMA-376.

**Large sheets.** A sheet of 500,000 rows and 10 columns is written and read row by row. The image must not
grow by 200 MB, and openpyxl must read the same values. Another workbook has 200,002 formulas. The image must
not grow by 500 MB when they are computed, and an edit must take less than a quarter of the time of the whole.

**Planted faults.** The checks must find faults, so `plant_faults.py` plants some, one at a time: a lost
relationship, a date one day wrong, a wrong shared string, an edit refused without need, a local name with the old number
of its sheet, a text in a formula that moved as if it were a reference, a drawing left behind, the old formula of the
totals of a table, a table that says it has no data when it has a record, a result that
is no longer true, a computed result that is one too large, one that is not there, a result of `NOW` that is one
second late, and a LibreOffice that does not compute.

**Examples.** The examples of this documentation run, and give the results that are written beside them.

## What is not checked

Excel was not available. No file was opened in Excel to see that it gives no warning. The schemas and the other
programs stand in for it. After an edit, nobody knows what Excel would compute: LibreOffice stands in for it too.

## Two ways to read a large sheet

Two parsers were compared on the sheet of 500,000 rows: the SAX parser of
[XML-XMLParser](https://github.com/pharo-contributions/XML-XMLParser), and a small reader made for this
format, which works on the bytes of the file as they are inflated. On the same computer, the small reader
took a third of the time and half of the memory. So the library has its own reader, and depends on no other
project.

It also refuses what a general parser accepts, such as entities, and knows the place of each element in the
bytes. The edits need these places.

## The ZIP archive

The library reads and writes ZIP archives with its own code. Pharo's `ZipArchive` can write a wrong
place for the list of the archive, as [an issue of Pharo](https://github.com/pharo-project/pharo/issues/19331)
says. The reader of this library accepts a file with this fault. Its writer copies the compressed bytes of a part
that does not change.
