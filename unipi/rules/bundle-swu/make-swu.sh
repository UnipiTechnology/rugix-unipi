#!/bin/bash
# Build the SWUpdate altboot full-install zip (.zip) from baked system artifacts.
#
# Port of packaging/swu/make-swu.sh onto the Rugix Bakery rule contract
# (RFD-0002). The zip mirrors the reference unipi-image-builder output: a flat
# archive of /boot/altboot rescue payload + archive.swu (+ uboot.swu for blob
# platforms). The zip member layout and names are FROZEN. A/B systems are
# refused structurally in prep-swu.py (use the `rauc-bundle` rule instead).
#
# sw-description rendering, per-artifact sha256 hashing and the .swu cpio
# packaging are delegated to Debian's `swugenerator` (>= 0.4). Partition
# images are pre-compressed here with pigz under the frozen
# `partition-<n>.<fs>.gz` member names and passed to swugenerator with
# `--no-compress`, so the tool hashes and packs them without renaming.
#
# Runs in the `swu` environment; the container cwd is the image WORKDIR
# (/work), NOT the outputs directory — declared outputs must be written to
# $WORK/outputs. Rule contract (see rule.toml):
#   /run/rugix/bakery/work/inputs/{image,filesystems,layer,layout,context}
#   /run/rugix/bakery/work/parameters.json
#   this rule directory provides prep-swu.py.
# The `layout` input is the plain Rugix ImageLayout TOML — the same file
# core/image-layout and core/image-populate-partitions consume. The target
# device and hardware compatibility come from the rule parameters
# (hardware-compatibility, mmcdev); there is no packaging file.
set -euo pipefail

WORK=/run/rugix/bakery/work
IN=$WORK/inputs
OUT=$WORK/outputs
RULE=/run/rugix/bakery/work/rule
RENDERED=$WORK/rendered
ZIP_OUT="$OUT/update.zip"

# Pin the collation used to enumerate zip members (frozen zip member order).
# The `swu` env generates en_US.UTF-8; a C-locale run would order members
# differently.
export LC_ALL=en_US.UTF-8

die() { echo "error: $*" >&2; exit 1; }
param() { jq -r "$1" "$WORK/parameters.json"; }

[ -f "$IN/image" ] || die "input 'image' not bound (assembled disk image)"
[ -d "$IN/filesystems" ] || die "input 'filesystems' not bound"
[ -d "$IN/layer" ] || die "input 'layer' not bound"
[ -f "$IN/layout" ] || die "input 'layout' not bound (plain ImageLayout TOML)"
[ -f "$IN/context" ] || die "input 'context' not bound"

# ── Render swugenerator inputs ─────────────────────────────────

rm -rf "$RENDERED"
PLATFORM_ARGS=()
PLATFORM=$(param '.platform // ""')
[ -z "$PLATFORM" ] || PLATFORM_ARGS=(--platform "$PLATFORM")
HW_ARGS=(--hardware-compatibility "$(param '.["hardware-compatibility"] // ""')")
HW_ARGS+=(--mmcdev "$(param '.["mmcdev"] // ""')")

echo ">>> [swu] rendering sw-description inputs from the assembly artifacts..."
python3 "$RULE/prep-swu.py" \
    --image "$IN/image" \
    --layout "$IN/layout" \
    --context "$IN/context" \
    "${HW_ARGS[@]}" \
    "${PLATFORM_ARGS[@]}" \
    --outdir "$RENDERED"

# Read the rendered helper manifest.
ROOTFS_PART=$(jq -r '.rootfs_partition' "$RENDERED/manifest.json")
HAS_UBOOT=$(jq -r '.has_uboot' "$RENDERED/manifest.json")

ROOTFS_TAR="$IN/filesystems/partition-${ROOTFS_PART}.tar"
[ -f "$ROOTFS_TAR" ] || die "rootfs tar ${ROOTFS_TAR} not found"

# Compress the partition images. Prefer pigz (parallel gzip) when available:
# the images are hundreds of MB and single-threaded gzip leaves most cores idle.
if command -v pigz >/dev/null 2>&1; then
    GZIP_CMD=(pigz -c)
else
    GZIP_CMD=(gzip -c)
fi

# ── Build archive.swu ─────────────────────────────────────────────────────

echo ">>> [swu] building archive.swu..."
STAGING=$WORK/swu-staging
rm -rf "$STAGING"
mkdir -p "$STAGING"

# clearfs.sh is a plain artifact for swugenerator (it appends its sha256).
install -m755 "$RENDERED/clearfs.sh" "$STAGING/clearfs.sh"

# Partition images, pre-compressed under the frozen member names
# (`partition-<n>.<fs>.gz`, fat32 written as `vfat`, exactly as the reference
# packaging produced them). sw-description pins `compressed = "zlib"`, and
# `--no-compress` keeps swugenerator from re-compressing or renaming them.
jq -c '.partitions[]' "$RENDERED/manifest.json" | while read -r part; do
    number=$(jq -r '.number' <<<"${part}")
    fstype=$(jq -r '.fstype' <<<"${part}")
    IMG_FILE="partition-${number}.img"
    OUT_NAME="partition-${number}.${fstype}.gz"
    SRC="$IN/filesystems/${IMG_FILE}"
    if [ ! -f "${SRC}" ]; then
        echo "error: partition image ${SRC} not found" >&2
        exit 1
    fi
    echo "    ${GZIP_CMD[0]} ${IMG_FILE} -> ${OUT_NAME}"
    "${GZIP_CMD[@]}" "${SRC}" > "${STAGING}/${OUT_NAME}"
done || exit 1

echo "    swugenerator: archive.swu"
# NOTE: options belong to the main parser — the `create` subcommand goes last.
swugenerator \
    --no-compress \
    --config "$RENDERED/config" \
    --sw-description "$RENDERED/sw-description.in" \
    --artifactory "$STAGING" \
    --swu-file "$WORK/archive.swu" \
    create

# ── Build uboot.swu (blob platforms only) ──────────────────────────────────

if [ "${HAS_UBOOT}" = "true" ]; then
    echo ">>> [swu] building uboot.swu..."
    UBOOT_STAGING=$WORK/uboot-staging
    rm -rf "${UBOOT_STAGING}"
    mkdir -p "${UBOOT_STAGING}"

    jq -c '.raw_blobs[]' "$RENDERED/manifest.json" | while read -r blob; do
        FILENAME=$(jq -r '.name' <<<"${blob}")
        SOURCE_PATH=$(jq -r '.source_path' <<<"${blob}")
        SOURCE="$IN/layer/${SOURCE_PATH}"
        if [ ! -f "${SOURCE}" ]; then
            echo "error: U-Boot blob ${SOURCE_PATH} not found in the layer input" >&2
            exit 1
        fi
        echo "    layer:${SOURCE_PATH} -> ${FILENAME}"
        cat "${SOURCE}" > "${UBOOT_STAGING}/${FILENAME}"
    done || exit 1

    echo "    swugenerator: uboot.swu"
    swugenerator \
        --no-compress \
        --config "$RENDERED/config" \
        --sw-description "$RENDERED/sw-uboot-description.in" \
        --artifactory "${UBOOT_STAGING}" \
        --swu-file "$WORK/uboot.swu" \
        create
fi

# ── Extract altboot files from the rootfs ─────────────────────────────────

echo ">>> [swu] extracting /boot/altboot from rootfs..."
ALTBOOT_DIR=$WORK/altboot
rm -rf "${ALTBOOT_DIR}"
mkdir -p "${ALTBOOT_DIR}"

if ! tar tf "${ROOTFS_TAR}" ./boot/altboot >/dev/null 2>&1; then
    die "/boot/altboot not found in rootfs tar — is unipi-altboot installed?"
fi

tar xf "${ROOTFS_TAR}" -C "${ALTBOOT_DIR}" ./boot/altboot

# ── Assemble zip (flat, frozen member order) ──────────────────────────────

echo ">>> [swu] assembling update.zip..."
ZIP_STAGING=$WORK/zip
rm -rf "${ZIP_STAGING}"
mkdir -p "${ZIP_STAGING}"

# Copy altboot files (flatten the boot/altboot/ prefix)
cp "${ALTBOOT_DIR}/boot/altboot/"* "${ZIP_STAGING}/"

# Hardlink .swu files into the staging dir
ln "$WORK/archive.swu" "${ZIP_STAGING}/archive.swu"
if [ "${HAS_UBOOT}" = "true" ]; then
    ln "$WORK/uboot.swu" "${ZIP_STAGING}/uboot.swu"
fi

# ── SBOM members (reference format: sbom/<image-name>_<version>.json) ──────

IMAGE_NAME=$(param '.["image-name"] // ""')
[ -n "${IMAGE_NAME}" ] || die "parameter 'image-name' must not be empty (sbom member names derive from it)"
RELEASE_VERSION=$(jq -r '."release-version" // ""' "$IN/context")
[ -n "${RELEASE_VERSION}" ] || die "build context carries no release-version"

[ -f "$IN/sbom.cdx.json" ] || die "input 'sbom.cdx.json' not bound"
[ -f "$IN/sbom.vex.json" ] || die "input 'sbom.vex.json' not bound"
SBOM_STAGING=$WORK/zip-sbom
rm -rf "${SBOM_STAGING}"
mkdir -p "${SBOM_STAGING}/sbom"
cp "$IN/sbom.cdx.json" "${SBOM_STAGING}/sbom/${IMAGE_NAME}_${RELEASE_VERSION}.cdx.json"
cp "$IN/sbom.vex.json" "${SBOM_STAGING}/sbom/${IMAGE_NAME}_${RELEASE_VERSION}.vex.json"

# Flat zip (junk paths, no directory entries). The .swu members are cpio
# archives wrapping gzip-compressed images, so store them (-0) instead of
# deflating incompressible data a second time; only the altboot files are
# compressed.
rm -f "${ZIP_OUT}"
altboot_members=()
for f in "${ZIP_STAGING}"/*; do
    case "$(basename "$f")" in
        archive.swu|uboot.swu) ;;
        *) altboot_members+=("$(basename "$f")") ;;
    esac
done
if [ "${#altboot_members[@]}" -gt 0 ]; then
    ( cd "${ZIP_STAGING}" && zip -Dj "${ZIP_OUT}" "${altboot_members[@]}" )
fi
( cd "${ZIP_STAGING}" && zip -0 -Dj "${ZIP_OUT}" archive.swu )
if [ "${HAS_UBOOT}" = "true" ]; then
    ( cd "${ZIP_STAGING}" && zip -0 -Dj "${ZIP_OUT}" uboot.swu )
fi
# SBOM members last, under sbom/ (reference format, incl. the directory entry).
( cd "${SBOM_STAGING}" && zip -r "${ZIP_OUT}" sbom )

[ -f "${OUT}/update.zip" ] || die "zip produced no output"

# ── Sanity checks (purpose-defining, hard failures) ───────────────────────

# sw-description must lead every .swu container (SWUpdate requires it to be
# the first member) — swugenerator guarantees it; assert it so a tool
# change cannot silently ship a broken bundle.
for swu_name in archive.swu uboot.swu; do
    f="${OUT}/update.zip"
    [ -f "${ZIP_STAGING}/${swu_name}" ] || continue
    first=$(cpio -it < "${ZIP_STAGING}/${swu_name}" 2>/dev/null | head -1)
    [ "$first" = "sw-description" ] || die "${swu_name}: first cpio member is '${first}', not 'sw-description'"
done

echo ">>> [swu] done: ${ZIP_OUT} ($(du -h "${ZIP_OUT}" | cut -f1))"
