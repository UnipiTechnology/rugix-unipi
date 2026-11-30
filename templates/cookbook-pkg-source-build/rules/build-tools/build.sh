#!/bin/sh
set -eu

WORK=/run/rugix/bakery/work
OUT=$WORK/outputs
ARCH=arm64
VERSION=$(jq -r '.version' "$WORK/parameters.json")
ARCHIVE_SHA256=$(jq -r '."archive-sha256"' "$WORK/parameters.json")
ARCHIVE=unipi-tools.tar.gz

curl --fail --location --retry 3 \
    "https://github.com/UnipiTechnology/unipi-tools/archive/refs/tags/${VERSION}.tar.gz" \
    --output "$ARCHIVE"
printf '%s  %s\n' "$ARCHIVE_SHA256" "$ARCHIVE" | sha256sum -c -
mkdir source
tar -xzf "$ARCHIVE" --strip-components=1 -C source
cd source

cat > debian/changelog <<EOF
unipi-tools (${VERSION}+local.1) unstable; urgency=medium

  * Build the checksum-verified upstream release.

 -- Packager <packager@localhost>  $(date -R)
EOF

dpkg-buildpackage -us -uc -b -a "$ARCH" -t aarch64-linux-gnu -d

PKG_VERSION=$(dpkg-parsechangelog -S Version)
install -d "$OUT/packages"
cp ../*_"${PKG_VERSION}_${ARCH}.deb" "$OUT/packages/"
