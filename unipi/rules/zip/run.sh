#!/bin/sh
set -eu

WORK=/run/rugix/bakery/work
rm -f "$WORK/outputs/archive.zip"
cd "$WORK/inputs/tree"
# -9: maximum deflate; zip64 handled implicitly.
zip -9 -X -q -r "$WORK/outputs/archive.zip" .
