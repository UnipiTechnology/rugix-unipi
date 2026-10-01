#!/bin/sh
set -eu

WORK=/run/rugix/bakery/work
IN=$WORK/inputs

STAGE=$WORK/stage
rm -rf "$STAGE"
mkdir -p "$STAGE"
ln -s "$IN/system.img" "$STAGE/system.img"
ln -s "$IN/sbom.zip" "$STAGE/sbom.zip"

rm -f "$WORK/outputs/release.zip"
cd "$STAGE"
# --no-dir-entries: flat archive; -9: maximum deflate; zip64 handled implicitly.
zip -9 -X --no-dir-entries "$WORK/outputs/release.zip" system.img sbom.zip
