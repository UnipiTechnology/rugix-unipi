#!/bin/bash
# Stamp the Unipi legacy image identity files.
#
# Single source of truth: the release identity lives in the bake invocation
# (`rugix-bakery bake system edge --release-id/--release-version`) and reaches
# this rule through the build-context.json input; the product name is static
# per system and comes from the image-name rule parameter. The same context
# feeds unipi/bundle-swu's sw-description version, so the rootfs files and the
# update bundle can never disagree.
#
# Writes the legacy layout (as the img-version recipe did):
#   /usr/share/unipi-info/unipi_image_name, unipi_image_version (real files)
#   /etc/unipi_image_name, /etc/unipi_image_version (relative symlinks)
#
# Runs in the default Bakery environment (needs coreutils + jq only).
# Rule contract (see rule.toml): /run/rugix/bakery/work/inputs/{tree,context},
# /run/rugix/bakery/work/parameters.json → outputs/tree.

set -euo pipefail

WORK=/run/rugix/bakery/work
IN=$WORK/inputs
OUT=$WORK/outputs
EPOCH=${SOURCE_DATE_EPOCH:-0}

die() { echo "error: $*" >&2; exit 1; }
param() { jq -r "$1" "$WORK/parameters.json"; }

[ -d "$IN/tree" ] || die "input 'tree' not bound"
[ -f "$IN/context" ] || die "input 'context' not bound (build-context.json)"

IMAGE_NAME=$(param '.["image-name"] // ""')
[ -n "$IMAGE_NAME" ] || die "parameter 'image-name' must not be empty"
IMAGE_VERSION=$(jq -r '."release-version" // ""' "$IN/context")
[ -n "$IMAGE_VERSION" ] || die "build context carries no release-version (pass --release-version to the bake)"

install -d "$OUT/tree"

# Reflink when the filesystem supports it; hardlinked inputs are read-only.
cp --archive --reflink=auto "$IN/tree/." "$OUT/tree/"

INFO_DIR="$OUT/tree/usr/share/unipi-info"
install -d "$INFO_DIR"
printf '%s\n' "$IMAGE_NAME" > "$INFO_DIR/unipi_image_name"
printf '%s\n' "$IMAGE_VERSION" > "$INFO_DIR/unipi_image_version"

# Relative targets, as the img-version recipe produced.
ln -sfn ../usr/share/unipi-info/unipi_image_name "$OUT/tree/etc/unipi_image_name"
ln -sfn ../usr/share/unipi-info/unipi_image_version "$OUT/tree/etc/unipi_image_version"

touch -d "@$EPOCH" "$INFO_DIR/unipi_image_name" "$INFO_DIR/unipi_image_version"

echo ">>> [img-info] ${IMAGE_NAME} ${IMAGE_VERSION}"
