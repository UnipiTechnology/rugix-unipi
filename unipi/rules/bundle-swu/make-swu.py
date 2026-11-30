#!/usr/bin/env python3
"""Assemble the flat SWUpdate altboot full-install zip from baked system artifacts.

The bundle-swu rule delegates per-artifact sha256 injection and cpio packaging to
Debian's ``swugenerator`` (0.4). This driver builds everything the tool cannot
express — the per-partition model from the assembled disk — and keeps the
frozen Unipi formats:

* sw-description entries with real version/platform/hardware values (no
  libconf @@shorthand@@ expansion),
* partition member names ``partition-<n>.<fs>.gz`` (fat32 rendered as vfat):
  images are pre-compressed with pigz/gzip and passed to swugenerator with
  ``--no-compress``, so they are hashed and packed under the frozen names
  without a second compression pass,
* clearfs.sh byte-compatible with the reference packaging,
* flat update.zip: altboot payload + archive.swu (+ uboot.swu on blob
  platforms) + sbom/ members.

The version, platform and hardware-compatibility values are known to this
script, so sw-description text is fully rendered here; swugenerator only has to
re-serialize and hash the result. A/B systems are refused structurally.
"""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
import tomllib
from pathlib import Path

# Pin the collation used to enumerate zip members (frozen zip member order).
# The `swu` env generates en_US.UTF-8 — a C-locale run would order members
# differently.
os.environ["LC_ALL"] = "en_US.UTF-8"

WORK = Path("/run/rugix/bakery/work")
IN = WORK / "inputs"
OUT = WORK / "outputs"
RENDERED = WORK / "rendered"
ZIP_STAGING = WORK / "zip"
SBOM_STAGING = WORK / "zip-sbom"
ZIP_OUT = OUT / "update.zip"


def die(message: str) -> None:
    print(f"error: {message}", file=sys.stderr)
    raise SystemExit(1)


# ── inputs ────────────────────────────────────────────────────────────────────

def load_context(path: Path) -> dict:
    with open(path) as f:
        return json.load(f)


def load_layout(path: Path) -> dict:
    with open(path, "rb") as f:
        return tomllib.load(f)


def load_geometry(image: Path) -> dict:
    """Dump the partition table of the assembled disk (sfdisk -J)."""
    try:
        dump = subprocess.run(
            ["sfdisk", "-J", str(image)],
            check=True,
            capture_output=True,
            text=True,
        )
    except (OSError, subprocess.CalledProcessError) as error:
        die(f"unable to dump the disk geometry from {image}: {error}")
    return json.loads(dump.stdout)["partitiontable"]


def read_parameters() -> dict:
    path = WORK / "parameters.json"
    if not path.is_file():
        die("parameters.json not found in the build work directory")
    with open(path) as f:
        return json.load(f)


def require_input(path: Path, kind: str) -> None:
    ok = path.is_dir() if kind == "directory" else path.is_file()
    if not ok:
        die(f"input {path.name!r} not bound (expected a {kind} at {path})")


# ── model ─────────────────────────────────────────────────────────────────────

def sfdisk_label(label: str) -> str:
    # sfdisk wants `dos` for MBR tables; the layout records "mbr".
    return "dos" if label == "mbr" else label


def sfdisk_type(label: str, ptype: str) -> str:
    """Normalize a partition type to the form `sfdisk` emits (no leading
    zeros for MBR, upper-case GUIDs for GPT) — the dump form the geometry is
    read from and the frozen clearfs.sh expects."""
    if label == "gpt":
        return ptype.upper()
    if len(ptype) == 2 and ptype[0] == "0" and ptype[1].isalnum():
        ptype = ptype.lstrip("0") or "0"
    return ptype


def fs_type_for_swu(manifest_fs: str) -> str:
    return "vfat" if manifest_fs == "fat32" else manifest_fs


def offset_to_swu(offset) -> str:
    """Render an offset the way the reference packaging did ("32k")."""
    if isinstance(offset, str):
        return offset
    if offset >= 1024 and offset % 1024 == 0:
        return f"{offset // 1024}k"
    return str(offset)


def build_manifest(layout: dict, geometry: dict, context: dict, platform: str) -> dict:
    """Assemble the packager model from the assembly artifacts.

    Slot semantics (RFD-0002): the partition with ``root == "system"`` is the
    ``rootfs`` slot; A/B systems declare it twice and are refused.
    """
    entries = layout.get("partitions", [])
    disks = geometry.get("partitions", [])

    if not entries:
        die('layout has no [[partitions]] entries')
    if len(entries) != len(disks):
        die(
            f"layout declares {len(entries)} partitions but the assembled disk "
            f"has {len(disks)}"
        )
    if geometry.get("label") != sfdisk_label(layout.get("type", "")):
        die(
            f"layout label {layout.get('type')!r} does not match the assembled "
            f"disk label {geometry.get('label')!r}"
        )

    system = context.get("system", "")
    if not system:
        die("build context does not carry the system name")
    platform = platform or system.split("-", 1)[-1]

    partitions = []
    for index, (entry, disk) in enumerate(zip(entries, disks), start=1):
        disk_number = Path(disk["node"]).name
        number = int(disk_number) if disk_number.isdigit() else index
        filesystem = entry.get("filesystem", {}).get("type")
        if not filesystem:
            die(f"partition {index} of the layout has no filesystem type")
        # `bootable` follows the *assembled disk*: MBR bootable flags are
        # physical fact that sfdisk dumps; GPT has none. Layout bootable on
        # MBR must match the disk (drift check).
        bootable = bool(disk.get("bootable", False))
        if (
            layout.get("type") == "mbr"
            and bool(entry.get("bootable", False)) != bootable
        ):
            die(
                f"partition {index}: layout bootable={bool(entry.get('bootable', False))} "
                f"but the assembled MBR says {bootable}"
            )
        partitions.append(
            {
                "number": number,
                "name": entry.get("name", ""),
                "filesystem": filesystem,
                "type": disk.get("type", ""),
                "bootable": bootable,
                "start_sector": disk["start"],
                "size_sectors": disk["size"],
                "content_root": entry.get("root", ""),
                "slot": "rootfs" if entry.get("root") == "system" else None,
            }
        )

    release_version = (
        context.get("release-version") or context.get("release-id") or "undefined"
    )

    return {
        "schema_version": 2,
        "platform": platform,
        "release": {"version": release_version, "id": release_version},
        "partition_table": {"label": layout.get("type", "")},
        "partitions": partitions,
        "raw_blobs": [
            {
                "name": Path(blob["file"]).name,
                # The blob bytes live in the rule's layer input at this path.
                "source_path": blob["file"],
                "offset": blob["offset"],
            }
            for blob in layout.get("raw-blobs", [])
        ],
    }


def require_single_rootfs(manifest: dict) -> None:
    rootfs = [p for p in manifest["partitions"] if p.get("slot") == "rootfs"]
    if len(rootfs) > 1:
        die(
            f"{len(rootfs)} rootfs slots in manifest (A/B) — the SWU is the "
            "single-boot altboot full-install format and must not be used with "
            "A/B systems (use the 'rauc' bundle rule instead)"
        )
    if not rootfs:
        die('no rootfs slot in manifest (no partition with root == "system" or slot "rootfs")')


# ── renderers (complete text; no libconf @@shorthand@@ expansion) ─────────────

def render_sfdisk_table(manifest: dict, mmcdev: str) -> str:
    """Generate an sfdisk-format partition table for clearfs.sh.

    The last partition's size is replaced with $((FULL_SIZE-start)) so it
    fills the target device regardless of eMMC capacity.
    """
    label = sfdisk_label(manifest["partition_table"]["label"])
    lines = [f"label: {label}", f"device: {mmcdev}", "unit: sectors", ""]
    partitions = manifest["partitions"]

    for i, part in enumerate(partitions):
        node = f"{mmcdev}p{part['number']}"

        if i == len(partitions) - 1:
            size_str = f"$((FULL_SIZE-{part['start_sector']}))"
        else:
            size_str = str(part["size_sectors"])

        entry = (
            f"{node} : start= {part['start_sector']}, "
            f"size= {size_str}, type={sfdisk_type(label, part['type'])}"
        )
        if part["bootable"]:
            if label == "gpt":
                entry += ', attrs="LegacyBIOSBootable"'
            else:
                entry += ", bootable"
        lines.append(entry)

    return "\n".join(lines) + "\n"


def render_sw_description(manifest: dict, mmcdev: str, hw_compat: list) -> str:
    platform = manifest["platform"]
    platform_upper = platform.upper()
    version = manifest["release"]["version"]
    hardware = ", ".join(f'"{compat}"' for compat in hw_compat)
    parts = manifest["partitions"]
    images = "".join(
        f"""        {{
            filename = "partition-{p['number']}.{fs_type_for_swu(p['filesystem'])}.gz";
            device = "{mmcdev}p{p['number']}";
            compressed = "zlib";
            installed-directly = true;
        }}{"," if not (idx == len(parts) - 1) else ""}
"""
        for idx, p in enumerate(parts)
    )
    return f"""software = {{
  version = "{version}";
  description = "Full OS Install for Unipi {platform_upper} based PLC/gateway";
  hardware-compatibility: [ {hardware} ];

  {platform} = {{
    scripts: (
        {{
            filename = "clearfs.sh";
            type = "preinstall";
            installed-directly = true;
        }}
    );

    images: (
{images}    );
  }};
}}
"""


def render_uboot_description(manifest: dict, mmcdev: str, hw_compat: list) -> str:
    platform = manifest["platform"]
    platform_upper = platform.upper()
    version = manifest["release"]["version"]
    hardware = ", ".join(f'"{compat}"' for compat in hw_compat)
    blobs = manifest["raw_blobs"]
    images = "".join(
        f"""        {{
            filename = "{b['name']}";
            device = "{mmcdev}";
            offset = "{offset_to_swu(b['offset'])}";
        }}{"," if not (idx == len(blobs) - 1) else ""}
"""
        for idx, b in enumerate(blobs)
    )
    return f"""software = {{
  version = "{version}";
  description = "U-boot update for Unipi {platform_upper} based PLC/gateway";
  hardware-compatibility: [ {hardware} ];

  {platform} = {{
    images: (
{images}    );
  }};
}}
"""


def render_clearfs_sh(manifest: dict, mmcdev: str) -> str:
    platform_upper = manifest["platform"].upper()
    sfdisk_table = render_sfdisk_table(manifest, mmcdev)
    return f"""#!/bin/sh
# Re-partition the eMMC for Unipi {platform_upper}
# Generated by the bundle-swu rule — partition table sourced from the assembled disk

# LEDs blinking in deploy (fast) mode
. /scripts/init-premount/ledfunc.sh.in
setled_deploy_mode

ENDING_SEC=33
MMC_SIZE_SEC=$(blockdev --getsz "{mmcdev}")
FULL_SIZE=$((MMC_SIZE_SEC - ENDING_SEC))

cat << EOF > /tmp/partable
{sfdisk_table}EOF

echo "I
/tmp/partable
p
w
" | fdisk "{mmcdev}"

rm /tmp/partable
sync
sleep 1
sync
"""


# ── compression + .swu packaging ──────────────────────────────────────────────

def gzip_cmd() -> list:
    # Prefer pigz (parallel gzip): the images are hundreds of MB and
    # single-threaded gzip leaves most cores idle.
    if shutil.which("pigz"):
        return ["pigz", "-c"]
    return ["gzip", "-c"]


def compress_partition(number: int, filesystem: str, staging: Path) -> None:
    src = IN / "partitions" / str(number)
    if not src.is_file():
        die(f"partition image {src} not found")
    out_name = f"partition-{number}.{fs_type_for_swu(filesystem)}.gz"
    out = staging / out_name
    print(f"    {gzip_cmd()[0]} partition-{number}.img -> {out_name}")
    with open(out, "wb") as out_file:
        subprocess.check_call([*gzip_cmd(), str(src)], stdout=out_file)


def run_swugenerator(staging: Path, sw_description: Path, swu_file: Path) -> None:
    # NOTE: options belong to the main parser — the `create` subcommand goes last.
    subprocess.check_call(
        [
            "swugenerator",
            "--no-compress",
            "--sw-description", str(sw_description),
            "--artifactory", str(staging),
            "--swu-file", str(swu_file),
            "create",
        ]
    )


def human_size(path: Path) -> str:
    size = path.stat().st_size
    for unit in ("B", "KiB", "MiB", "GiB"):
        if size < 1024 or unit == "GiB":
            return f"{size:.1f}{unit}" if unit != "B" else f"{size}B"
        size /= 1024
    return "?"


# ── zip + assertions ──────────────────────────────────────────────────────────

def zip_flat_members(zip_out: Path, staging: Path, members: list) -> None:
    subprocess.check_call(["zip", "-Dj", str(zip_out), *members], cwd=staging)


def zip_stored_member(zip_out: Path, staging: Path, member: str) -> None:
    subprocess.check_call(["zip", "-0", "-Dj", str(zip_out), member], cwd=staging)


def assert_first_cpio_member(swu_path: Path) -> None:
    with open(swu_path, "rb") as f:
        first = subprocess.check_output(["cpio", "-it"], stdin=f, text=True).splitlines()[0]
    # sw-description must lead every .swu container (SWUpdate requires it to be
    # the first member) — swugenerator guarantees it; assert it so a tool
    # change cannot silently ship a broken bundle.
    if first != "sw-description":
        die(f"{swu_path.name}: first cpio member is '{first}', not 'sw-description'")


# ── main ──────────────────────────────────────────────────────────────────────

def main() -> None:
    params = read_parameters()

    platform_arg = (params.get("platform") or "").strip()
    hw_params = (params.get("hardware-compatibility") or "").strip()
    mmcdev = (params.get("mmcdev") or "").strip()
    image_name = (params.get("image-name") or "").strip()

    # ── inputs ────────────────────────────────────────────────────────────────
    image = IN / "image"
    partitions_dir = IN / "partitions"
    rootfs = IN / "rootfs"
    layer = IN / "layer"
    layout_path = IN / "layout"
    context_path = IN / "context"
    sbom_cdx = IN / "sbom.cdx.json"
    sbom_vex = IN / "sbom.vex.json"

    require_input(image, "file")
    require_input(partitions_dir, "directory")
    require_input(rootfs, "directory")
    require_input(layer, "directory")
    require_input(layout_path, "file")
    require_input(context_path, "file")

    if not mmcdev:
        die("mmcdev must not be empty (bind the bundle rule parameter)")
    if hw_params:
        hw_compat = [e.strip() for e in hw_params.split(",") if e.strip()]
    else:
        hw_compat = ["1.0"]

    # Fail fast: altboot payload comes straight from the rootfs tree.
    altboot_src = rootfs / "boot" / "altboot"
    if not altboot_src.is_dir():
        die("/boot/altboot not found in the rootfs tree — is unipi-altboot installed?")

    # ── model + validation ────────────────────────────────────────────────────
    context = load_context(context_path)
    layout = load_layout(layout_path)
    geometry = load_geometry(image)

    manifest = build_manifest(layout, geometry, context, platform_arg)
    require_single_rootfs(manifest)
    has_uboot = bool(manifest.get("raw_blobs"))

    if not image_name:
        die("parameter 'image-name' must not be empty (sbom member names derive from it)")
    release_version = context.get("release-version", "")
    if not release_version:
        die("build context carries no release-version")

    require_input(sbom_cdx, "file")
    require_input(sbom_vex, "file")

    # ── render complete sw-description artifacts ──────────────────────────────
    if RENDERED.exists():
        shutil.rmtree(RENDERED)
    RENDERED.mkdir(parents=True)
    print(">>> [swu] rendering sw-description inputs from the assembly artifacts...")

    sw_description = RENDERED / "sw-description"
    sw_description.write_text(render_sw_description(manifest, mmcdev, hw_compat))

    clearfs = RENDERED / "clearfs.sh"
    clearfs.write_text(render_clearfs_sh(manifest, mmcdev))
    clearfs.chmod(0o755)

    if has_uboot:
        (RENDERED / "sw-uboot-description").write_text(
            render_uboot_description(manifest, mmcdev, hw_compat)
        )

    # ── archive.swu ────────────────────────────────────────────────────────────
    print(">>> [swu] building archive.swu...")
    archive_staging = WORK / "swu-staging"
    if archive_staging.exists():
        shutil.rmtree(archive_staging)
    archive_staging.mkdir(parents=True)
    shutil.copy2(clearfs, archive_staging / "clearfs.sh")
    (archive_staging / "clearfs.sh").chmod(0o755)

    # Partition images, pre-compressed under the frozen member names
    # (`partition-<n>.<fs>.gz`, fat32 written as `vfat`). sw-description pins
    # `compressed = "zlib"` and `--no-compress` keeps swugenerator from
    # re-compressing or renaming them.
    for part in manifest["partitions"]:
        compress_partition(part["number"], part["filesystem"], archive_staging)

    print("    swugenerator: archive.swu")
    archive_swu = WORK / "archive.swu"
    run_swugenerator(archive_staging, sw_description, archive_swu)

    # ── uboot.swu (blob platforms only) ───────────────────────────────────────
    uboot_swu = None
    if has_uboot:
        print(">>> [swu] building uboot.swu...")
        uboot_staging = WORK / "uboot-staging"
        if uboot_staging.exists():
            shutil.rmtree(uboot_staging)
        uboot_staging.mkdir(parents=True)

        for blob in manifest["raw_blobs"]:
            source = IN / "layer" / blob["source_path"]
            if not source.is_file():
                die(f"U-Boot blob {blob['source_path']} not found in the layer input")
            print(f"    layer:{blob['source_path']} -> {blob['name']}")
            shutil.copy2(source, uboot_staging / blob["name"])

        print("    swugenerator: uboot.swu")
        uboot_swu = WORK / "uboot.swu"
        run_swugenerator(
            uboot_staging, RENDERED / "sw-uboot-description", uboot_swu
        )

    # ── copy /boot/altboot straight from the rootfs tree ──────────────────────
    print(">>> [swu] copying /boot/altboot from the rootfs tree...")
    altboot_files = sorted(p for p in altboot_src.iterdir() if p.is_file())
    if not altboot_files:
        die("/boot/altboot is empty in the rootfs tree — is unipi-altboot installed?")

    # ── zip staging ───────────────────────────────────────────────────────────
    print(">>> [swu] assembling update.zip...")
    if ZIP_STAGING.exists():
        shutil.rmtree(ZIP_STAGING)
    ZIP_STAGING.mkdir(parents=True)

    for f in altboot_files:
        shutil.copy2(f, ZIP_STAGING / f.name)

    # Hardlink .swu files into the staging dir
    os.link(archive_swu, ZIP_STAGING / "archive.swu")
    if has_uboot:
        os.link(uboot_swu, ZIP_STAGING / "uboot.swu")

    # ── sbom members (reference format: sbom/<image-name>_<version>.json) ─────
    if SBOM_STAGING.exists():
        shutil.rmtree(SBOM_STAGING)
    (SBOM_STAGING / "sbom").mkdir(parents=True)
    shutil.copy2(sbom_cdx, SBOM_STAGING / "sbom" / f"{image_name}_{release_version}.cdx.json")
    shutil.copy2(sbom_vex, SBOM_STAGING / "sbom" / f"{image_name}_{release_version}.vex.json")

    # Flat zip (junk paths, no directory entries). The .swu members are cpio
    # archives wrapping gzip-compressed images, so store them (-0) instead of
    # deflating incompressible data a second time; only the altboot files are
    # compressed.
    if ZIP_OUT.exists():
        ZIP_OUT.unlink()
    altboot_members = [f.name for f in altboot_files]
    if altboot_members:
        zip_flat_members(ZIP_OUT, ZIP_STAGING, altboot_members)
    zip_stored_member(ZIP_OUT, ZIP_STAGING, "archive.swu")
    if has_uboot:
        zip_stored_member(ZIP_OUT, ZIP_STAGING, "uboot.swu")
    # SBOM members last, under sbom/ (reference format, incl. the directory entry).
    subprocess.check_call(["zip", "-r", str(ZIP_OUT), "sbom"], cwd=SBOM_STAGING)

    if not ZIP_OUT.is_file():
        die("zip produced no output")

    # ── sanity checks (purpose-defining, hard failures) ───────────────────────
    for swu_name in ("archive.swu", "uboot.swu"):
        staged = ZIP_STAGING / swu_name
        if staged.is_file():
            assert_first_cpio_member(staged)

    print(f">>> [swu] done: {ZIP_OUT} ({human_size(ZIP_OUT)})")



if __name__ == "__main__":
    main()
