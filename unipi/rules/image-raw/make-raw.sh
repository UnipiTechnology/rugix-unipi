#!/bin/sh
set -eu

WORK=/run/rugix/bakery/work
IN=$WORK/inputs/image
OUT=$WORK/outputs
STAGE=$WORK/staging

die() { echo "error: $*" >&2; exit 1; }

[ -f "$IN" ] || die "input 'image' not bound (assembled raw disk image)"

rm -rf "$STAGE"
mkdir -p "$STAGE"

# zip members keep the archive relative name; the member must be `system.raw`,
# so re-expose the input image under that name (hardlink when on the same
# filesystem, copy otherwise).
ln "$IN" "$STAGE/system.raw" 2>/dev/null || cp "$IN" "$STAGE/system.raw"

rm -f "$OUT/system.raw.zip"
( cd "$STAGE" && zip -q -D "$OUT/system.raw.zip" system.raw )

[ -f "$OUT/system.raw.zip" ] || die "zip produced no output"
echo ">>> [raw] done: system.raw.zip ($(du -h "$OUT/system.raw.zip" | cut -f1))"
