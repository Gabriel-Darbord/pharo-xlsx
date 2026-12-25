#!/bin/sh
# Fetches the schemas of ECMA-376 that describe a workbook: the transitional
# ones of part 4 and those of the package, in part 2. They come from Ecma
# International, and this repository does not hold them.
#
#   scripts/fetch-schemas.sh [directory]
set -eu

site=https://ecma-international.org/wp-content/uploads
directory=${1:-test-data/schemas}

# fetch ARCHIVE SHA256 INNER-ARCHIVE
fetch() {
  curl --fail --silent --show-error --location --retry 3 --output "$directory/outer.zip" "$site/$1"
  echo "$2  $directory/outer.zip" | shasum -a 256 -c - >/dev/null
  unzip -qo -d "$directory" "$directory/outer.zip" "$3"
  unzip -qo -d "$directory" "$directory/$3"
  rm "$directory/outer.zip" "$directory/$3"
}

mkdir -p "$directory"
fetch ECMA-376-4_5th_edition_december_2016.zip \
  bd25da1109f73762356596918bf5ff8b74a1331642dba5f1c1d1dfc6bed34ecd \
  OfficeOpenXML-XMLSchema-Transitional.zip
fetch ECMA-376-2_5th_edition_december_2021.zip \
  1d489dc491168ea1f9e9a59063acc8dd5f02b4ad1d21aa7ec19ba9a58d020c70 \
  OpenPackagingConventions-XMLSchema.zip

echo "$(find "$directory" -name '*.xsd' | wc -l | tr -d ' ') schemas in $directory"
