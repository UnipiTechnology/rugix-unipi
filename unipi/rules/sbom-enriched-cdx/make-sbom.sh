#!/bin/sh

set -eu

WORK=/run/rugix/bakery/work
IN=$WORK/inputs
OUT=$WORK/outputs
RULE=/run/rugix/bakery/work/rule

die() { echo "error: $*" >&2; exit 1; }

ROOTFS=$IN/rootfs
# TODO: param?
SYSTEM="system"

[ -d "$ROOTFS" ] || die "input 'rootfs' not bound"

# ── Generate the CycloneDX SBOM with trivy ───────────────────────────────
CDX=$WORK/sbom.cdx.json
echo ">>> [sbom] trivy rootfs ($(trivy --version 2>/dev/null | head -1 | awk '{print $NF}'))..."
trivy rootfs \
    --quiet --offline-scan --pkg-types os,library \
    --format cyclonedx --output "$CDX" \
    "$ROOTFS"

# ── Enrich + VEX ─────────────────────────────────────────────────────────

echo ">>> [sbom] enriching the CycloneDX SBOM..."
python3 "$RULE/enrich-cdx.py" "$CDX" "$ROOTFS"

echo ">>> [sbom] adapting the kernel VEX..."
VEX=$WORK/sbom.vex.json
python3 "$RULE/gen-vex.py" "$CDX" \
    "$ROOTFS/usr/share/doc/unipi-kernel/vex.cdx.json" > "$VEX"

# ── Publish ──────────────────────────────────────────────────────────────

mkdir -p "$OUT"
cp "$CDX" "$OUT/sbom.cdx.json"
cp "$VEX" "$OUT/sbom.vex.json"

STAGE=$WORK/stage
rm -rf "$STAGE"
mkdir -p "$STAGE/sbom"
cp "$CDX" "$STAGE/sbom/${SYSTEM}.cdx.json"
cp "$VEX" "$STAGE/sbom/${SYSTEM}.vex.json"
rm -f "$OUT/sbom.zip"
( cd "$STAGE" && zip -q -r "$OUT/sbom.zip" sbom )

echo ">>> [sbom] done: sbom.cdx.json ($(du -h "$OUT/sbom.cdx.json" | cut -f1)), sbom.vex.json, sbom.zip"
