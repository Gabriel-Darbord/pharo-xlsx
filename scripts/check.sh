#!/bin/sh
# Compares this library with openpyxl, Apache POI and the schemas of ECMA-376.
#
#   PHARO="path/to/pharo path/to/Pharo.image" scripts/check.sh WORK [EVERY]
#
# The image holds the group 'checks' of the baseline. WORK is a folder to fill,
# which is replaced. EVERY takes a sample: with 10, every tenth workbook of POI and a
# tenth of the random edits. A sample leaves out the sheet of 500,000 rows.
#
# It needs Java 17, Maven, and a Python with checks/requirements.txt, which
# PYTHON can name. Run fetch-poi-files.sh and fetch-schemas.sh before.
set -eu

here=$(cd "$(dirname "$0")/.." && pwd)
work=${1:?a folder to fill}
every=${2:-1}
python=${PYTHON:-python3}
all=${XLSX_TEST_DATA:-$here/test-data/poi/test-data/spreadsheet}
schemas=$here/test-data/schemas
checks=$here/checks

for each in originals dumps edited operations random jars examples scale \
  sequences sequences-edited sequences-dumps simple simple-edited simple-poi simple-dumps; do
  rm -rf "${work:?}/$each"
done
mkdir -p "$work/originals" "$work/dumps"
work=$(cd "$work" && pwd)
originals=$work/originals
# The two workbooks of plant_faults.py are in each sample.
find "$all" -maxdepth 1 -name '*.xls[xm]' | LC_ALL=C sort |
  awk -v every="$every" 'NR % every == 0 || /\/(45544\.xlsx|ExcelWithAttachments\.xlsm)$/' |
  while IFS= read -r file; do ln -s "$file" "$originals/"; done
echo "$(find "$originals" -type l | wc -l | tr -d ' ') workbooks"

# The seed is fixed, so that a failure can be seen again.
"$python" -I "$checks/random_edits.py" "$work/sequences" $((2500 / every)) 2
"$python" -I "$checks/random_edits.py" "$work/simple" $((700 / every)) 1 --simple
"$python" -I "$checks/make_scale.py" "$work/scale"

# PHARO is a command and its arguments.
pharo() {
  # shellcheck disable=SC2086
  $PHARO eval "$1"
}
pharo "XLSXExamples run: ({ '$here/README.md' asFileReference } , ('$here/docs' asFileReference filesMatching: '*.md')) in: '$work/examples' asFileReference"
pharo "XLSXCheckRun on: '$originals' asFileReference in: '$work' asFileReference"
pharo "XLSXCheckRun editsIn: '$work' asFileReference"
[ "$every" -gt 1 ] || pharo "XLSXCheckRun largeIn: '$work' asFileReference"

mvn --quiet --batch-mode --file "$checks/poi/pom.xml" dependency:copy-dependencies "-DoutputDirectory=$work/jars"
poi() {
  java -Xmx4g -Dlog4j2.level=OFF -cp "$work/jars/*" "$checks/poi/$1" "$2" "$3"
}
poi PoiEdit.java "$work/simple" "$work/simple-poi"
# The dumps of openpyxl are made beside those of POI.
{
  "$python" -I "$checks/dump_openpyxl.py" "$originals" "$work/dumps/openpyxl"
  "$python" -I "$checks/dump_openpyxl.py" "$work/sequences-edited" "$work/sequences-dumps/openpyxl"
} &
openpyxl=$!
poi PoiDump.java "$originals" "$work/dumps/poi"
poi PoiDump.java "$work/sequences-edited" "$work/sequences-dumps/poi"
poi PoiDump.java "$work/simple-edited" "$work/simple-dumps/pharo"
poi PoiDump.java "$work/simple-poi" "$work/simple-dumps/poi"
wait $openpyxl

failed=
check() {
  name=$1
  shift
  echo "== $name"
  "$python" -I "$checks/$name" "$@" || failed="$failed $name"
}
check compare_dumps.py "$work/dumps/pharo" "$work/dumps/openpyxl" "$work/dumps/poi" "$checks/known-differences.tsv"
check compare_edits.py "$originals" "$work/edited"
check compare_outcomes.py "$work/operations" "$checks/outcomes.tsv"
check compare_moves.py "$originals" "$work/operations"
check compare_sheets.py "$originals" "$work/operations"
check compare_sequences.py "$work/sequences" "$work/sequences-edited" "$work/sequences-dumps/openpyxl" "$work/sequences-dumps/poi"
check compare_poi.py "$work/simple" "$work/simple-edited" "$work/simple-dumps/pharo" "$work/simple-dumps/poi"
check compare_random.py "$work/random"
check validate.py "$schemas" "$work/random" "$work/sequences-edited"
[ "$every" -gt 1 ] || check compare_large.py "$work/large.xlsx" 500000
check plant_faults.py "$originals" "$work"

if [ -n "$failed" ]; then
  echo "Failed:$failed"
  exit 1
fi
echo "All checks passed"
