#!/bin/bash
# Build a SWUpdate update archive (.zip) from rugix-bakery build output.
#
# Usage: make-swu.sh <system>
#   e.g. make-swu.sh baseos-edge
#
# Produces: $RUGIX_PACKAGING_DIR/<system>.zip
#
# Must run inside the rugix-bakery container.
#
# The zip mirrors the reference unipi-image-builder output: a flat archive of
# /boot/altboot rescue payload + archive.swu (+ uboot.swu for patron/gate).

set -euo pipefail

SYSTEM="${1:?usage: make-swu.sh <system>}"
PLATFORM="${SYSTEM#baseos-}"
# Self-locate: templates and render_sw_description.py live next to this script.
PACKAGING_DIR="$(cd "$(dirname "$0")" && pwd)"
OUT_DIR="${RUGIX_PACKAGING_DIR:-build/${SYSTEM}/packaging}"
mkdir -p "${OUT_DIR}"

if [ ! -f "build/${SYSTEM}/system.img" ]; then
    echo "error: build/${SYSTEM}/system.img not found — run 'bakery bake image ${SYSTEM}' first" >&2
    exit 1
fi
if [ ! -f "build/${SYSTEM}/bsp/rugix-bsp.toml" ]; then
    echo "error: build/${SYSTEM}/bsp/rugix-bsp.toml not found" >&2
    exit 1
fi

# Absolute build dir — we cd into temp dirs later, so relative paths would break.
BUILD_DIR="$(cd "build/${SYSTEM}" && pwd)"

TMPDIR=$(mktemp -d)
trap 'rm -rf "${TMPDIR}"' EXIT

echo ">>> [swu] dumping partition table from system.img..."
sfdisk -d --json "${BUILD_DIR}/system.img" > "${TMPDIR}/sfdisk.json"

echo ">>> [swu] rendering sw-description + clearfs.sh..."
python3 "${PACKAGING_DIR}/render_sw_description.py" \
    --bsp "${BUILD_DIR}/bsp/rugix-bsp.toml" \
    --platform-name "${PLATFORM}" \
    --sfdisk "${TMPDIR}/sfdisk.json" \
    --build-info "${BUILD_DIR}/system-build-info.json" \
    --outdir "${TMPDIR}/rendered"

# Read manifest
PARTITIONS=$(jq -c '.partitions' "${TMPDIR}/rendered/manifest.json")
HAS_UBOOT=$(jq -r '.has_uboot' "${TMPDIR}/rendered/manifest.json")
ROOTFS_PART=$(jq -r '.rootfs_partition' "${TMPDIR}/rendered/manifest.json")

if [ "${ROOTFS_PART}" = "null" ]; then
    echo "error: could not determine rootfs partition (no ext4 partition with root='system')" >&2
    exit 1
fi

ROOTFS_TAR="${BUILD_DIR}/filesystems/partition-${ROOTFS_PART}.tar"
if [ ! -f "${ROOTFS_TAR}" ]; then
    echo "error: rootfs tar ${ROOTFS_TAR} not found" >&2
    exit 1
fi

# --- Build archive.swu ---
echo ">>> [swu] building archive.swu..."
ARCHIVE_DIR="${TMPDIR}/archive"
mkdir -p "${ARCHIVE_DIR}"

cp "${TMPDIR}/rendered/sw-description" "${ARCHIVE_DIR}/"
cp "${TMPDIR}/rendered/clearfs.sh" "${ARCHIVE_DIR}/"
chmod +x "${ARCHIVE_DIR}/clearfs.sh"

# Gzip partition images
PART_COUNT=$(echo "${PARTITIONS}" | jq 'length')
for i in $(seq 0 $((PART_COUNT - 1))); do
    IMG_FILE=$(echo "${PARTITIONS}" | jq -r ".[${i}].image")
    OUT_NAME=$(echo "${PARTITIONS}" | jq -r ".[${i}].filename")
    SRC="${BUILD_DIR}/filesystems/${IMG_FILE}"
    if [ ! -f "${SRC}" ]; then
        echo "error: partition image ${SRC} not found" >&2
        exit 1
    fi
    echo "    gzip ${IMG_FILE} -> ${OUT_NAME}"
    gzip -c "${SRC}" > "${ARCHIVE_DIR}/${OUT_NAME}"
done

( cd "${ARCHIVE_DIR}" && ls -1 | cpio -H newc -o ) > "${TMPDIR}/archive.swu"

# --- Build uboot.swu (patron/gate only) ---
if [ "${HAS_UBOOT}" = "true" ]; then
    echo ">>> [swu] building uboot.swu..."
    UBOOT_DIR="${TMPDIR}/uboot"
    mkdir -p "${UBOOT_DIR}"

    cp "${TMPDIR}/rendered/sw-uboot-description" "${UBOOT_DIR}/sw-description"

    UBOOT_COUNT=$(jq '.uboot_images | length' "${TMPDIR}/rendered/manifest.json")
    for i in $(seq 0 $((UBOOT_COUNT - 1))); do
        FILENAME=$(jq -r ".uboot_images[${i}].filename" "${TMPDIR}/rendered/manifest.json")
        SOURCE_PATH=$(jq -r ".uboot_images[${i}].source_path" "${TMPDIR}/rendered/manifest.json")
        echo "    extract ${SOURCE_PATH} -> ${FILENAME}"
        tar xf "${ROOTFS_TAR}" -O "./${SOURCE_PATH}" > "${UBOOT_DIR}/${FILENAME}"
    done

    ( cd "${UBOOT_DIR}" && ls -1 | cpio -H newc -o ) > "${TMPDIR}/uboot.swu"
fi

# --- Extract altboot files from rootfs ---
echo ">>> [swu] extracting /boot/altboot from rootfs..."
ALTBOOT_DIR="${TMPDIR}/altboot"
mkdir -p "${ALTBOOT_DIR}"

# Check altboot exists in the tar
if ! tar tf "${ROOTFS_TAR}" ./boot/altboot >/dev/null 2>&1; then
    echo "error: /boot/altboot not found in rootfs tar — is unipi-altboot installed?" >&2
    exit 1
fi

tar xf "${ROOTFS_TAR}" -C "${ALTBOOT_DIR}" ./boot/altboot

# --- Assemble zip ---
ZIP_OUT="${OUT_DIR}/${SYSTEM}.zip"
echo ">>> [swu] assembling ${SYSTEM}.zip..."
ZIP_STAGING="${TMPDIR}/zip"
mkdir -p "${ZIP_STAGING}"

# Copy altboot files (flatten the boot/altboot/ prefix)
cp "${ALTBOOT_DIR}/boot/altboot/"* "${ZIP_STAGING}/"

# Hardlink .swu files into the staging dir
ln "${TMPDIR}/archive.swu" "${ZIP_STAGING}/archive.swu"
if [ "${HAS_UBOOT}" = "true" ]; then
    ln "${TMPDIR}/uboot.swu" "${ZIP_STAGING}/uboot.swu"
fi

# Flat zip (junk paths, no directory entries)
( cd "${ZIP_STAGING}" && zip -Dj "${ZIP_OUT}" * )

echo ">>> [swu] done: ${ZIP_OUT}"
