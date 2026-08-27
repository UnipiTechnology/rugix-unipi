#!/bin/sh
# Expose image version/name (sourced from Rugix's `/etc/rugix/system-build-info.json`)
# under Unipi's traditional paths so consumers are decoupled from the image builder.
set -eu

INFO=/etc/rugix/system-build-info.json
[ -r "$INFO" ] || exit 0

name=$(sed -nE 's/^\s*"name"\s*:\s*"([^"]*)".*/\1/p' "$INFO" | head -n1)
version=$(sed -nE 's/^\s*"version"\s*:\s*"([^"]*)".*/\1/p' "$INFO" | head -n1)

[ -n "$name" ]    || name=unknown
[ -n "$version" ] || version=0.0

UNIPI_INFO_DIR=/usr/share/unipi-info
mkdir -p "$UNIPI_INFO_DIR"
echo "$version" > "$UNIPI_INFO_DIR/unipi_image_version"
echo "$name"    > "$UNIPI_INFO_DIR/unipi_image_name"

ln -sf "../..$UNIPI_INFO_DIR/unipi_image_version" /etc/unipi_image_version
ln -sf "../..$UNIPI_INFO_DIR/unipi_image_name"    /etc/unipi_image_name
