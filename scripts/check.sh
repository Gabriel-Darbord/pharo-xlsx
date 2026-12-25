#!/bin/sh
# Compares this library with openpyxl, Apache POI and the schemas of ECMA-376.
#
#   PHARO="path/to/pharo path/to/Pharo.image" scripts/check.sh WORK [EVERY]
#
# The image holds the group 'checks' of the baseline. WORK is a folder to fill,
# which is replaced. EVERY takes a sample: with 10, every tenth workbook of POI. A
# sample leaves out the sheet of 500,000 rows.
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

rm -rf "$work/originals" "$work/dumps" "$work/edited" "$work/random" "$work/jars" "$work/examples"
mkdir -p "$work/originals" "$work/dumps"
work=$(cd "$work" && pwd)
originals=$work/originals
# The workbook of plant_faults.py is in each sample.
find "$all" -maxdepth 1 -name '*.xls[xm]' | LC_ALL=C sort |
  awk -v every="$every" 'NR % every == 0 || /\/45544\.xlsx$/' |
  while IFS= read -r file; do ln -s "$file" "$originals/"; done
echo "$(find "$originals" -type l | wc -l | tr -d ' ') workbooks"

# PHARO is a command and its arguments.
pharo() {
  # shellcheck disable=SC2086
  $PHARO eval "$1"
}
pharo "XLSXExamples run: ({ '$here/README.md' asFileReference } , ('$here/docs' asFileReference filesMatching: '*.md')) in: '$work/examples' asFileReference"
pharo "XLSXCheckRun on: '$originals' asFileReference in: '$work' asFileReference"
[ "$every" -gt 1 ] || pharo "XLSXCheckRun largeIn: '$work' asFileReference"

"$python" -I "$checks/dump_openpyxl.py" "$originals" "$work/dumps/openpyxl" &
openpyxl=$!
mvn --quiet --batch-mode --file "$checks/poi/pom.xml" dependency:copy-dependencies "-DoutputDirectory=$work/jars"
java -Xmx4g -Dlog4j2.level=OFF -cp "$work/jars/*" "$checks/poi/PoiDump.java" "$originals" "$work/dumps/poi"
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
check compare_rows.py "$originals" "$work/edited"
check compare_sheets.py "$originals" "$work/edited"
check compare_random.py "$work/random"
check validate.py "$schemas" "$work/random"
[ "$every" -gt 1 ] || check compare_large.py "$work/large.xlsx" 500000
check plant_faults.py "$originals" "$work"

if [ -n "$failed" ]; then
  echo "Failed:$failed"
  exit 1
fi
echo "All checks passed"
