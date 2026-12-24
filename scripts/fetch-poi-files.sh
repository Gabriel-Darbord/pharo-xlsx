#!/bin/sh
# Fetches the workbooks that Apache POI is tested with, at the commit that the
# checks are written for. This repository does not hold them: they belong to
# POI, and only the checks need them.
#
#   scripts/fetch-poi-files.sh [directory]
set -eu

commit=fbc525241500155221aab68dbf33749f6874372c
directory=${1:-test-data/poi}

mkdir -p "$directory"
git -C "$directory" init --quiet
git -C "$directory" config core.autocrlf false
git -C "$directory" sparse-checkout set --no-cone '/test-data/spreadsheet/*.xlsx' '/test-data/spreadsheet/*.xlsm'
git -C "$directory" fetch --quiet --depth 1 --filter=blob:none https://github.com/apache/poi "$commit"
git -C "$directory" -c remote.origin.url=https://github.com/apache/poi checkout --quiet --force FETCH_HEAD

echo "$(find "$directory/test-data/spreadsheet" -name '*.xls[xm]' | wc -l | tr -d ' ') workbooks in $directory/test-data/spreadsheet"
