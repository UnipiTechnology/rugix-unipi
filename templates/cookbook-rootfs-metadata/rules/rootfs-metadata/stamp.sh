#!/bin/sh
set -eu

WORK=/run/rugix/bakery/work
IN=$WORK/inputs
OUT=$WORK/outputs

install -d "$OUT/tree"
cp --archive --reflink=auto "$IN/tree/." "$OUT/tree/"
install -D -m 0644 "$IN/context" "$OUT/tree/etc/example-release.json"
touch -d "@${SOURCE_DATE_EPOCH:-0}" "$OUT/tree/etc/example-release.json"
