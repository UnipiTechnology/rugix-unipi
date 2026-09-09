#!/bin/bash
# Package the baked raw disk image.
#
# Usage: make-raw.sh <system>
#   e.g. make-raw.sh baseos-neuron
#
# Produces: $RUGIX_PACKAGING_DIR/system.raw.zip containing `system.raw`
#           (default build/<system>/packaging/)
#
# rugix-bakery already bakes a complete raw disk image from the BSP layout
# (build/<system>/system.img), so there is nothing to reassemble here: the image
# is copied into the packaging directory as `system.img`, exposed under the
# reference name `system.raw` via a symlink, and shipped zipped as
# `system.raw.zip`.
#
# NOTE: rugix-bakery bakes a partition's root including the contents of nested
# partitions, so the root ext4 carries a duplicate copy of /boot/firmware (which
# is also on the FAT partition). The reference builder excluded nested partition
# roots from their parent; that exclusion belongs in rugix-bakery, not here.
#
# Must run inside the rugix-bakery container.

set -euo pipefail

SYSTEM="${1:?usage: make-raw.sh <system>}"
OUT_DIR="${RUGIX_PACKAGING_DIR:-build/${SYSTEM}/packaging}"
SRC="build/${SYSTEM}/system.img"

if [ ! -f "${SRC}" ]; then
    echo "error: ${SRC} not found — run 'bakery bake image ${SYSTEM}' first" >&2
    exit 1
fi

mkdir -p "${OUT_DIR}"
OUT_DIR="$(cd "${OUT_DIR}" && pwd)"
SRC="$(cd "$(dirname "${SRC}")" && pwd)/$(basename "${SRC}")"

echo ">>> [raw] packaging system.raw from ${SRC}..."
rm -f "${OUT_DIR}/system.img" "${OUT_DIR}/system.raw" "${OUT_DIR}/system.raw.zip"

cp "${SRC}" "${OUT_DIR}/system.img"
ln -s system.img "${OUT_DIR}/system.raw"

# zip follows symlinks, so the archive member is `system.raw`.
( cd "${OUT_DIR}" && zip -q -D system.raw.zip system.raw )

echo ">>> [raw] done: ${OUT_DIR}/system.raw.zip ($(du -h "${OUT_DIR}/system.raw.zip" | cut -f1))"
