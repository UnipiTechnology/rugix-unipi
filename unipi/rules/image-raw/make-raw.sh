#!/bin/sh
# Package the baked raw disk image as system.raw.zip.
#
# Port of packaging/raw/make-raw.sh onto the Rugix Bakery rule contract. The
# bakery already assembles the complete raw disk image (system.img), so there
# is nothing to reassemble: the image is shipped as the sole zip member named
# `system.raw` (junk paths, no directory entries), exactly as the fork
# packaging produced it. Release tooling composes/renames the deliverable
# (<product>_<version>.raw.zip, possibly alongside the SBOM bundle).
#
# Env-less rule: runs with the bakery's own tools (zip is part of the bakery
# image) and starts in the rule outputs directory; the image mount is enormous,
# so the member is hardlinked into a staging directory when possible.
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
