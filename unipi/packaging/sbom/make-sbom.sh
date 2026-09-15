#!/bin/bash
# Generate the image SBOM as a post-processing packaging step.
#
# Usage: make-sbom.sh <system>
#   e.g. make-sbom.sh baseos-gate
#
# This reimplements the SBOM flow of the standalone unipi-image-builder
# (packaging/sbom/: Makefile.common + Makefile.trivy + Makefile.bundle):
# extract the built root filesystem, run `trivy rootfs` over it, enrich the
# CycloneDX with per-package provenance/CPE (enrich-cdx.py) and adapt the
# kernel VEX (gen-vex.py), then publish the results.
#
# Produces:
#   $RUGIX_PACKAGING_DIR/<system>.cdx.json   enriched CycloneDX SBOM
#   $RUGIX_PACKAGING_DIR/<system>.vex.json   kernel VEX (possibly empty)
#   $RUGIX_PACKAGING_DIR/<system>.sbom.zip   both, under sbom/ (best effort)
# and refreshes the canonical build/<system>/sbom.cdx.json that CI consumes
# (the build job uploads it to the package registry for the DependencyTrack
# jobs), overwriting the syft SBOM rugix-bakery generates during the bake.
#
# Runs on the HOST, not inside the rugix-bakery container: trivy and python3
# live on the runner image, while the bakery image ships neither (it only has
# syft). run-builder special-cases the `sbom` packaging accordingly.
#
# Requires: trivy, python3, tar. `zip` is optional (only for the bundle).

set -euo pipefail

SYSTEM="${1:?usage: make-sbom.sh <system>}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# Packaging output directory; run-builder sets RUGIX_PACKAGING_DIR, the default
# keeps standalone invocation working. Resolve to an absolute path: the bundle
# step runs from a temporary directory, where a relative path would not resolve.
OUT_DIR="${RUGIX_PACKAGING_DIR:-build/${SYSTEM}/packaging}"
mkdir -p "${OUT_DIR}"
OUT_DIR="$(cd "${OUT_DIR}" && pwd)"

if [ ! -d "build/${SYSTEM}" ]; then
    echo "error: build/${SYSTEM} not found — run 'bakery bake image ${SYSTEM}' first" >&2
    exit 1
fi
BUILD_DIR="$(cd "build/${SYSTEM}" && pwd)"
BSP="${BUILD_DIR}/bsp/rugix-bsp.toml"

if [ ! -f "${BSP}" ]; then
    echo "error: ${BSP} not found" >&2
    exit 1
fi

TRIVY="${SBOM_TRIVY:-trivy}"
if ! command -v "${TRIVY}" >/dev/null 2>&1; then
    echo "error: '${TRIVY}' not found — the sbom packaging needs trivy on PATH" >&2
    exit 1
fi
if ! command -v python3 >/dev/null 2>&1; then
    echo "error: python3 not found — needed for enrich-cdx.py / gen-vex.py" >&2
    exit 1
fi

TMPDIR=$(mktemp -d)
trap 'rm -rf "${TMPDIR}"' EXIT

# ── Locate the root filesystem tar ───────────────────────────────────────
#
# rugix-bakery writes filesystems/partition-<n>.tar for every ext4 partition
# that has a root; <n> is the partition's 1-based index in the BSP layout.
# Identify the root filesystem as make-raw.sh does (the partition whose root
# path contains every other partition's root path) and print its index.

echo ">>> [sbom] locating the root filesystem in bsp/rugix-bsp.toml..."
ROOT_PART="$(
    python3 - "${BSP}" <<'PY'
import sys, tomllib

bsp = tomllib.load(open(sys.argv[1], "rb"))
layout = bsp.get("image", {}).get("layout") or {}
partitions = layout.get("partitions") or []
if not partitions:
    sys.exit("error: [image.layout] declares no partitions")

roots = [p.get("root") for p in partitions]

def is_prefix(parent, child):
    return child == parent or child.startswith(parent.rstrip("/") + "/")

candidates = [
    i
    for i, root in enumerate(roots)
    if root and all(other is None or is_prefix(root, other) for other in roots)
]
if not candidates:
    sys.exit("error: cannot locate the root filesystem partition — no partition root contains all the others")
root_idx = min(candidates, key=lambda i: len(roots[i]))
print(root_idx + 1)
PY
)"

ROOTFS_TAR="${BUILD_DIR}/filesystems/partition-${ROOT_PART}.tar"
if [ ! -f "${ROOTFS_TAR}" ]; then
    echo "error: root filesystem tar ${ROOTFS_TAR} not found" >&2
    exit 1
fi

# ── Extract the root filesystem ──────────────────────────────────────────

ROOTFS="${TMPDIR}/rootfs"
mkdir -p "${ROOTFS}"
echo ">>> [sbom] extracting $(basename "${ROOTFS_TAR}")..."
tar --exclude='./dev/*' -xf "${ROOTFS_TAR}" -C "${ROOTFS}"

# ── Generate the CycloneDX SBOM with trivy ───────────────────────────────
#
# Same flags as the standalone image builder: --pkg-types os,library makes the
# SBOM carry both the OS (dpkg) packages and the language libraries with purls
# that match the DependencyTrack vulnerability databases. Passed explicitly so
# the output stays stable regardless of the host trivy version.

CDX="${TMPDIR}/sbom.cdx.json"
echo ">>> [sbom] trivy rootfs (${TRIVY} $( "${TRIVY}" --version 2>/dev/null | head -1 | awk '{print $NF}' ))..."
"${TRIVY}" rootfs \
    --quiet --offline-scan --pkg-types os,library \
    --format cyclonedx --output "${CDX}" \
    "${ROOTFS}"

# ── Enrich + VEX ─────────────────────────────────────────────────────────
# (both copied from unipi-image-builder/packaging/sbom/, stdlib-only)

echo ">>> [sbom] enriching the CycloneDX SBOM..."
python3 "${SCRIPT_DIR}/enrich-cdx.py" "${CDX}" "${ROOTFS}"

echo ">>> [sbom] adapting the kernel VEX..."
VEX="${TMPDIR}/sbom.vex.json"
python3 "${SCRIPT_DIR}/gen-vex.py" "${CDX}" \
    "${ROOTFS}/usr/share/doc/unipi-kernel/vex.cdx.json" > "${VEX}"

# ── Publish ──────────────────────────────────────────────────────────────
#
# Canonical location consumed by CI. The syft SBOM rugix-bakery generated during
# the bake is overwritten; its SPDX sibling is now inconsistent with the trivy
# CycloneDX and consumed by nobody, so drop it.

cp "${CDX}" "${BUILD_DIR}/sbom.cdx.json"
cp "${VEX}" "${BUILD_DIR}/sbom.vex.json"
rm -f "${BUILD_DIR}/sbom.spdx.json"

cp "${CDX}" "${OUT_DIR}/${SYSTEM}.cdx.json"
cp "${VEX}" "${OUT_DIR}/${SYSTEM}.vex.json"

# Bundle both under sbom/ (reference image builder shipped <image>.sbom.zip).
# Optional: `zip` may be absent, which must not fail the build.
if command -v zip >/dev/null 2>&1; then
    STAGE="${TMPDIR}/stage"
    mkdir -p "${STAGE}/sbom"
    cp "${CDX}" "${STAGE}/sbom/${SYSTEM}.cdx.json"
    cp "${VEX}" "${STAGE}/sbom/${SYSTEM}.vex.json"
    rm -f "${OUT_DIR}/${SYSTEM}.sbom.zip"
    ( cd "${STAGE}" && zip -q -r "${OUT_DIR}/${SYSTEM}.sbom.zip" sbom )
else
    echo ">>> [sbom] zip not found — skipping the .sbom.zip bundle" >&2
fi

echo ">>> [sbom] done: ${OUT_DIR}/${SYSTEM}.cdx.json ($(du -h "${OUT_DIR}/${SYSTEM}.cdx.json" | cut -f1)), ${OUT_DIR}/${SYSTEM}.vex.json"
