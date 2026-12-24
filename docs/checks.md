# Checks

The tests of the package `XLSX-Tests` need no file. The checks of this page compare the library with
other programs, on the files that Apache POI is tested with. CI runs them on each change: all the files
on Pharo 14, and a sample on Pharo 13 and 15.

## Run them

They need Java 17, Maven, Python 3.12, and an image with the group `Checks`.

```sh
scripts/fetch-poi-files.sh
scripts/fetch-schemas.sh
python3 -m venv venv && venv/bin/pip install -r checks/requirements.txt
PYTHON=venv/bin/python PHARO="pharo Pharo.image" scripts/check.sh work
```

`scripts/check.sh work 10` takes one file out of ten.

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

**Rows.** Two rows are added, and two are removed. The script moves the rows of the original itself, with its
own rules for formulas, and expects to read the same in the copy.

**Sheets.** A sheet is added, and one is removed. The other sheets stay the same.

**Writing.** 200 workbooks are made at random from a seed, with every kind of value, styles, formats,
widths, frozen rows, filters, links, tables and merged cells. openpyxl must read what was put in, and
nothing more. Each part must be valid for the schemas of ECMA-376.

**Large sheets.** A sheet of 500,000 rows and 10 columns is written and read row by row. The image must not
grow by 200 MB, and openpyxl must read the same values.

**Planted faults.** The check must find faults, so `plant_faults.py` plants some, one at a time: a lost
relationship, a date one day wrong and a wrong shared string.

**Examples.** The examples of this documentation run, and give the results that are written beside them.

## What is not checked

Excel and LibreOffice were not available. No file was opened in Excel to see that it gives no
warning. The schemas and the two other libraries stand in for it.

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
