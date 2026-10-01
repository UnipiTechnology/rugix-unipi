#!/usr/bin/env python3

"""Prepare swugenerator inputs from baked system artifacts.

The rule delegates sw-description variable expansion, per-artifact sha256
hashing, and cpio packaging to Debian's ``swugenerator`` (0.4). This script
builds only what the tool cannot express — the per-partition loop over the
baked layout — and keeps the frozen Unipi formats:

* sw-description entries with ``@@version@@`` / ``@@platform@@`` /
  ``@@hardware@@`` placeholders, expanded by swugenerator from the generated
  libconf config,
* partition member names ``partition-<n>.<fs>.gz`` (fat32 rendered as vfat):
  the images are pre-compressed by make-swu.sh with pigz and are passed to
  swugenerator with ``--no-compress``, so they are hashed and packed under
  the frozen names without a second compression pass,
* clearfs.sh byte-compatible with the reference packaging.

swugenerator injects a ``sha256`` attribute per artifact (an integrity
improvement over the frozen pre-port format; the member set and order are
unchanged). A/B systems are still refused structurally.
"""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
import tomllib
from pathlib import Path


def die(message: str) -> None:
    print(f"error: {message}", file=sys.stderr)
    raise SystemExit(1)


def load_context(path: Path) -> dict:
    with open(path) as f:
        return json.load(f)


def load_layout(path: Path) -> dict:
    with open(path, "rb") as f:
        return tomllib.load(f)


def load_geometry(image: Path) -> dict:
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


def validate(manifest: dict) -> dict:
    rootfs = [p for p in manifest["partitions"] if p.get("slot") == "rootfs"]
    if len(rootfs) > 1:
        die(
            f"{len(rootfs)} rootfs slots in manifest (A/B) — the SWU is the "
            "single-boot altboot full-install format and must not be used with "
            "A/B systems (use the 'rauc' bundle rule instead)"
        )
    if not rootfs:
        die('no rootfs slot in manifest (no partition with root == "system" or slot "rootfs")')
    return rootfs[0]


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


def fs_type_for_swu(manifest_fs: str) -> str:
    return "vfat" if manifest_fs == "fat32" else manifest_fs


def offset_to_swu(offset) -> str:
    """Render an offset the way the reference packaging did ("32k")."""
    if isinstance(offset, str):
        return offset
    if offset >= 1024 and offset % 1024 == 0:
        return f"{offset // 1024}k"
    return str(offset)


def generate_sfdisk_table(manifest: dict, mmcdev: str) -> str:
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


def render_sw_description(manifest: dict, mmcdev: str) -> str:
    platform_upper = manifest["platform"].upper()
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
    sfdisk_table = generate_sfdisk_table(manifest, mmcdev)
    return f"""software = {{
  version = "@@version@@";
  description = "Full OS Install for Unipi {platform_upper} based PLC/gateway";
  hardware-compatibility: [ @@hardware@@ ];

  @@platform@@ = {{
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


def render_uboot(manifest: dict, mmcdev: str) -> str:
    platform_upper = manifest["platform"].upper()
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
  version = "@@version@@";
  description = "U-boot update for Unipi {platform_upper} based PLC/gateway";
  hardware-compatibility: [ @@hardware@@ ];

  @@platform@@ = {{
    images: (
{images}    );
  }};
}}
"""


def render_clearfs_sh(manifest: dict, mmcdev: str) -> str:
    platform_upper = manifest["platform"].upper()
    sfdisk_table = generate_sfdisk_table(manifest, mmcdev)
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


def render_config(manifest: dict, hardware_compatibility: list) -> str:
    hardware = ", ".join(f'"{compat}"' for compat in hardware_compatibility)
    escaped_hardware = hardware.replace('"', '\\"')
    version = manifest["release"]["version"]
    platform = manifest["platform"]
    return (
        # NOTE: swugenerator 0.4 only flattens a top-level `variables` section.
        "variables = {\n"
        f'    version = "{version}";\n'
        f'    platform = "{platform}";\n'
        # The value carries a quoted, comma-separated list — escape the
        # inner quotes for libconf so @@hardware@@ expands to `[ "1.0", … ]`
        # in the sw-description.
        f'    hardware = "{escaped_hardware}";\n'
        "};\n"
    )


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Prepare swugenerator inputs from baked system artifacts."
    )
    parser.add_argument(
        "--image", required=True, help="Assembled disk image (sfdisk geometry)"
    )
    parser.add_argument(
        "--layout",
        required=True,
        help="Plain Rugix ImageLayout TOML — the same file core/image-layout "
        "and core/image-populate-partitions consume",
    )
    parser.add_argument(
        "--context", required=True, help="Build context artifact (system, release)"
    )
    parser.add_argument(
        "--platform",
        default="",
        help="Override the SWU platform name (default: derived from the system name)",
    )
    parser.add_argument(
        "--mmcdev",
        default="",
        help="Target device for the full install, e.g. /dev/mmcblk0 "
        "(bundle rule parameter 'mmcdev'; required)",
    )
    parser.add_argument(
        "--hardware-compatibility",
        default="",
        help="sw-description hardware-compatibility entries, comma-separated "
        "(bundle rule parameter; default: '1.0')",
    )
    parser.add_argument("--outdir", required=True, help="Output directory")
    args = parser.parse_args()

    geometry = load_geometry(Path(args.image))
    layout = load_layout(Path(args.layout))
    context = load_context(Path(args.context))
    manifest = build_manifest(layout, geometry, context, args.platform)
    rootfs = validate(manifest)

    mmcdev = args.mmcdev.strip()
    if not mmcdev:
        die("mmcdev must not be empty (bind the bundle rule parameter)")
    if args.hardware_compatibility.strip():
        hw_compat = [
            entry.strip() for entry in args.hardware_compatibility.split(",") if entry.strip()
        ]
    else:
        hw_compat = ["1.0"]

    has_uboot = bool(manifest.get("raw_blobs", []))

    outdir = Path(args.outdir)
    outdir.mkdir(parents=True, exist_ok=True)

    (outdir / "sw-description.in").write_text(render_sw_description(manifest, mmcdev))
    if has_uboot:
        (outdir / "sw-uboot-description.in").write_text(
            render_uboot(manifest, mmcdev)
        )
    (outdir / "clearfs.sh").write_text(render_clearfs_sh(manifest, mmcdev))
    (outdir / "config").write_text(render_config(manifest, hw_compat))

    helper = {
        "rootfs_partition": rootfs["number"],
        "has_uboot": has_uboot,
        "platform": manifest["platform"],
        "version": manifest["release"]["version"],
        # Drives the partition image packing in make-swu.sh.
        "partitions": [
            {
                "number": p["number"],
                "fstype": fs_type_for_swu(p["filesystem"]),
            }
            for p in manifest["partitions"]
        ],
        "raw_blobs": manifest.get("raw_blobs", []),
    }
    (outdir / "manifest.json").write_text(json.dumps(helper, indent=2))

    print(
        "rendered: sw-description.in, clearfs.sh, config"
        + (", sw-uboot-description.in" if has_uboot else "")
    )


if __name__ == "__main__":
    main()
